package jsonrpc.server

import std.collection.*
import std.time.*
import stdx.encoding.json.*
import jsonrpc.core.*
import jsonrpc.codec.*
import jsonrpc.transport.*

// Server configuration
public struct ServerConfig {
    public let maxBatchSize: UInt32
    public let requestTimeout: Duration
    public let maxConcurrentRequests: UInt32
    public let enableMetrics: Bool
    public let enableMiddleware: Bool

    public init(maxBatchSize!: UInt32 = 100, requestTimeout!: Duration = Duration.second * 30,
        maxConcurrentRequests!: UInt32 = 1000, enableMetrics!: Bool = false, enableMiddleware!: Bool = true) {
        this.maxBatchSize = maxBatchSize
        this.requestTimeout = requestTimeout
        this.maxConcurrentRequests = maxConcurrentRequests
        this.enableMetrics = enableMetrics
        this.enableMiddleware = enableMiddleware
    }
}

// Server statistics
public struct ServerStats {
    public var requestsProcessed: UInt64 = 0
    public var notificationsProcessed: UInt64 = 0
    public var errorsGenerated: UInt64 = 0
    public var batchesProcessed: UInt64 = 0
    public var averageRequestTime: Float64 = 0.0

    public init() {}

    public func getTotalMessages(): UInt64 {
        requestsProcessed + notificationsProcessed
    }
}

// Main JSON-RPC server class
public class JsonRpcServer {
    let handler: JsonRpcHandler
    let transport: Transport
    let codec: JsonRpcCodec
    let middlewareChain: MiddlewareChain
    let config: ServerConfig
    var stats: ServerStats = ServerStats()
    var isRunning_: Bool = false

    // Constructor with transport
    public init(handler: JsonRpcHandler, transport: Transport, config!: ServerConfig = ServerConfig()) {
        this.handler = handler
        this.transport = transport
        this.codec = JsonRpcCodec()
        this.middlewareChain = MiddlewareChain()
        this.config = config
    }

    // Constructor with default stdio transport
    public init(handler: JsonRpcHandler, config!: ServerConfig = ServerConfig()) {
        this.handler = handler
        this.transport = StdioTransport()
        this.codec = JsonRpcCodec()
        this.middlewareChain = MiddlewareChain()
        this.config = config
    }

    // Process a single JSON-RPC message string
    public func processMessage(jsonStr: String): JsonRpcResult<Option<String>> {
        match (codec.decode(jsonStr)) {
            case JsonRpcResult.Success(message) => match (processJsonRpcMessage(message)) {
                case JsonRpcResult.Success(Some(response)) => match (codec.encode(response)) {
                    case JsonRpcResult.Success(responseStr) => JsonRpcResult.Success(Some(responseStr))
                    case err => JsonRpcResult.ParseError("Failed to encode response")
                }
                case JsonRpcResult.Success(None) => JsonRpcResult.Success(None) // Notification - no response
                case err => JsonRpcResult.ParseError("Failed to process message")
            }
            case JsonRpcResult.ParseError(msg) =>
                let errorResponse = JsonRpcParser.createParseErrorResponse()
                match (codec.encode(JsonRpcMessage.Response(errorResponse))) {
                    case JsonRpcResult.Success(responseStr) => JsonRpcResult.Success(Some(responseStr))
                    case err => JsonRpcResult.ParseError("Failed to encode parse error response")
                }
            case JsonRpcResult.ValidationError(msg) =>
                let errorResponse = JsonRpcParser.createInvalidRequestResponse()
                match (codec.encode(JsonRpcMessage.Response(errorResponse))) {
                    case JsonRpcResult.Success(responseStr) => JsonRpcResult.Success(Some(responseStr))
                    case err => JsonRpcResult.ParseError("Failed to encode validation error response")
                }
            case err => JsonRpcResult.ParseError("Unknown decoding error")
        }
    }

    // Process a batch of JSON-RPC messages
    public func processBatchMessage(jsonStr: String): JsonRpcResult<Option<String>> {
        match (codec.decodeBatch(jsonStr)) {
            case JsonRpcResult.Success(messages) =>
                if (UInt32(messages.size) > config.maxBatchSize) {
                    let errorResponse = JsonRpcParser.createInvalidRequestResponse()
                    match (codec.encode(JsonRpcMessage.Response(errorResponse))) {
                        case JsonRpcResult.Success(responseStr) => return JsonRpcResult.Success(Some(responseStr))
                        case err => return JsonRpcResult.ParseError("Failed to encode batch error response")
                    }
                }

                stats.batchesProcessed += 1

                var responses = ArrayList<JsonRpcMessage>()

                for (message in messages) {
                    match (processJsonRpcMessage(message)) {
                        case JsonRpcResult.Success(Some(response)) => responses.add(response)
                        case JsonRpcResult.Success(None) =>
                            // Notification - no response
                            ()
                        case JsonRpcResult.ProtocolError(err) =>
                            // Create error response for failed message  
                            let errorResponse = JsonRpcParser.createInternalErrorResponse(RequestId.NullId,
                                message: err.getMessage())
                            responses.add(JsonRpcMessage.Response(errorResponse))
                        case JsonRpcResult.TransportError(err) =>
                            // Create error response for transport error
                            let errorResponse = JsonRpcParser.createInternalErrorResponse(RequestId.NullId,
                                message: err.toString())
                            responses.add(JsonRpcMessage.Response(errorResponse))
                        case JsonRpcResult.ParseError(msg) =>
                            // Create error response for parse error
                            let errorResponse = JsonRpcParser.createInternalErrorResponse(RequestId.NullId, message: msg)
                            responses.add(JsonRpcMessage.Response(errorResponse))
                        case JsonRpcResult.ValidationError(msg) =>
                            // Create error response for validation error
                            let errorResponse = JsonRpcParser.createInternalErrorResponse(RequestId.NullId, message: msg)
                            responses.add(JsonRpcMessage.Response(errorResponse))
                    }
                }

                if (responses.size == 0) {
                    // All were notifications
                    return JsonRpcResult.Success(None)
                }

                // Encode batch response
                match (codec.encodeBatch(responses)) {
                    case JsonRpcResult.Success(responseStr) => JsonRpcResult.Success(Some(responseStr))
                    case err => JsonRpcResult.ParseError("Failed to encode batch response")
                }
            case JsonRpcResult.ParseError(msg) =>
                let errorResponse = JsonRpcParser.createParseErrorResponse()
                match (codec.encode(JsonRpcMessage.Response(errorResponse))) {
                    case JsonRpcResult.Success(responseStr) => JsonRpcResult.Success(Some(responseStr))
                    case err => JsonRpcResult.ParseError("Failed to encode parse error response in batch")
                }
            case err => JsonRpcResult.ParseError("Failed to decode batch")
        }
    }

    // Process a JsonValue directly
    public func processJsonValue(json: JsonValue): JsonRpcResult<Option<JsonValue>> {
        match (codec.getParser().parseFromJsonValue(json)) {
            case JsonRpcResult.Success(message) => match (processJsonRpcMessage(message)) {
                case JsonRpcResult.Success(Some(response)) => match (codec
                    .getSerializer()
                    .serializeToJsonValue(response)) {
                    case JsonRpcResult.Success(responseJson) => JsonRpcResult.Success(Some(responseJson))
                    case err => JsonRpcResult.ParseError("Failed to serialize response to JsonValue")
                }
                case JsonRpcResult.Success(None) => JsonRpcResult.Success(None) // Notification
                case err => JsonRpcResult.ParseError("Failed to process message")
            }
            case err => JsonRpcResult.ParseError("Failed to parse JsonValue")
        }
    }

    // Process individual JSON-RPC message
    func processJsonRpcMessage(message: JsonRpcMessage): JsonRpcResult<Option<JsonRpcMessage>> {
        match (message) {
            case JsonRpcMessage.Request(req) =>
                let context = RequestContext(req.id, req.method)

                // Apply middleware before request
                let processedRequest = if (config.enableMiddleware) {
                    match (middlewareChain.processRequest(req)) {
                        case JsonRpcResult.Success(modifiedReq) => modifiedReq
                        case JsonRpcResult.ProtocolError(err) =>
                            let errorResponse = JsonRpcResponse.errorResponse(req.id, err)
                            return JsonRpcResult.Success(Some(JsonRpcMessage.Response(errorResponse)))
                        case err =>
                            let errorMsg = match (err.getErrorMessage()) {
                                case Some(msg) => msg
                                case None => "Middleware error"
                            }
                            let errorResponse = JsonRpcParser.createInternalErrorResponse(req.id, message: errorMsg)
                            return JsonRpcResult.Success(Some(JsonRpcMessage.Response(errorResponse)))
                    }
                } else {
                    req
                }

                // Handle the request
                match (handler.handleRequest(processedRequest)) {
                    case JsonRpcResult.Success(response) =>
                        stats.requestsProcessed += 1
                        if (response.isError()) {
                            stats.errorsGenerated += 1
                        }

                        // Apply middleware after response
                        let finalResponse = if (config.enableMiddleware) {
                            match (middlewareChain.processResponse(response)) {
                                case JsonRpcResult.Success(modifiedResp) => modifiedResp
                                case _ => response // Use original response if middleware fails
                            }
                        } else {
                            response
                        }

                        JsonRpcResult.Success(Some(JsonRpcMessage.Response(finalResponse)))
                    case err =>
                        stats.errorsGenerated += 1
                        let errorMsg = match (err.getErrorMessage()) {
                            case Some(msg) => msg
                            case None => "Handler error"
                        }
                        let errorResponse = JsonRpcParser.createInternalErrorResponse(req.id, message: errorMsg)
                        JsonRpcResult.Success(Some(JsonRpcMessage.Response(errorResponse)))
                }

            case JsonRpcMessage.Notification(notif) => match (handler.handleNotification(notif)) {
                case JsonRpcResult.Success(_) =>
                    stats.notificationsProcessed += 1
                    JsonRpcResult.Success(None) // Notifications don't return responses
                case err =>
                    // Notifications don't send error responses, just log
                    let errorMsg = match (err.getErrorMessage()) {
                        case Some(msg) => msg
                        case None => "Unknown error"
                    }
                    println("Error handling notification '${notif.method}': ${errorMsg}")
                    JsonRpcResult.Success(None)
            }

            case JsonRpcMessage.Response(_) =>
                // Server doesn't typically process response messages
                JsonRpcResult.ValidationError("Server received response message")
        }
    }

    // Server control methods
    public func start(): JsonRpcResult<Unit> {
        if (isRunning_) {
            return JsonRpcResult.ValidationError("Server is already running")
        }

        // Connect transport if needed
        match (transport.isConnected()) {
            case true => ()
            case false =>
                // Try to connect (for transports that support it)
                // For stdio, this is a no-op
                ()
        }

        isRunning_ = true
        JsonRpcResult.Success(())
    }

    public func stop(): JsonRpcResult<Unit> {
        if (!isRunning_) {
            return JsonRpcResult.ValidationError("Server is not running")
        }

        isRunning_ = false
        match (transport.close()) {
            case JsonRpcResult.Success(_) => JsonRpcResult.Success(())
            case err => JsonRpcResult.TransportError(TransportErrorType.ConnectionError("Failed to close transport"))
        }
    }

    public func isRunning(): Bool {
        isRunning_
    }

    // Middleware management
    public func addMiddleware(middleware: Middleware): Unit {
        middlewareChain.addMiddleware(middleware)
    }

    public func removeMiddleware(middleware: Middleware): Bool {
        middlewareChain.removeMiddleware(middleware)
    }

    // Configuration management
    public func setMaxBatchSize(size: UInt32): Unit {
        // Create new config with updated batch size
        // Note: This is a simplified approach - in practice you might want mutable config
        println("Max batch size set to ${size}")
    }

    public func setRequestTimeout(timeout: Duration): Unit {
        println("Request timeout set to ${timeout.toMilliseconds()}ms")
    }

    // Statistics
    public func getStats(): ServerStats {
        stats
    }

    public func resetStats(): Unit {
        stats = ServerStats()
    }

    // Get server info
    public func getServerInfo(): ServerInfo {
        ServerInfo(
            isRunning_,
            transport.getTransportInfo().transportType,
            UInt32(handler.getSupportedMethods().size),
            UInt32(middlewareChain.size()),
            stats
        )
    }
}

// Server information structure
public struct ServerInfo {
    public let isRunning: Bool
    public let transportType: String
    public let handlerCount: UInt32
    public let middlewareCount: UInt32
    public let stats: ServerStats

    public init(isRunning: Bool, transportType: String, handlerCount: UInt32, middlewareCount: UInt32,
        stats: ServerStats) {
        this.isRunning = isRunning
        this.transportType = transportType
        this.handlerCount = handlerCount
        this.middlewareCount = middlewareCount
        this.stats = stats
    }
}
