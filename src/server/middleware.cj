package jsonrpc.server

import std.collection.*
import jsonrpc.core.*

// Middleware interface for processing requests and responses
public interface Middleware {
    // Called before request is handled
    func beforeRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcRequest>

    // Called after response is generated  
    func afterResponse(response: JsonRpcResponse): JsonRpcResult<JsonRpcResponse>

    // Called when an error occurs
    func onError(error: JsonRpcError, context: RequestContext): JsonRpcResult<JsonRpcError>

    // Get middleware name for identification
    func getName(): String

    // Get middleware priority (lower numbers = higher priority)
    func getPriority(): Int32
}

// Middleware chain for processing multiple middleware in order
public class MiddlewareChain {
    let middlewares: ArrayList<Middleware> = ArrayList<Middleware>()

    public init() {}

    // Add middleware to the chain
    public func addMiddleware(middleware: Middleware): Unit {
        middlewares.add(middleware)
        // Sort by priority after adding
        sortMiddlewaresByPriority()
    }

    // Remove middleware from the chain
    public func removeMiddleware(middleware: Middleware): Bool {
        var newMiddlewares = ArrayList<Middleware>()
        var found = false
        for (m in middlewares) {
            if (m.getName() != middleware.getName()) {
                newMiddlewares.add(m)
            } else {
                found = true
            }
        }
        if (found) {
            middlewares.clear()
            for (m in newMiddlewares) {
                middlewares.add(m)
            }
        }
        return found
    }

    // Process request through middleware chain
    public func processRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcRequest> {
        var currentRequest = request

        for (middleware in middlewares) {
            match (middleware.beforeRequest(currentRequest)) {
                case JsonRpcResult.Success(modifiedRequest) => currentRequest = modifiedRequest
                case err => return err
            }
        }

        JsonRpcResult.Success(currentRequest)
    }

    // Process response through middleware chain (in reverse order)
    public func processResponse(response: JsonRpcResponse): JsonRpcResult<JsonRpcResponse> {
        var currentResponse = response

        // Process in reverse order
        let reversedMiddlewares = ArrayList<Middleware>()
        for (i in (middlewares.size - 1)..0) {
            match (middlewares.get(i)) {
                case Some(middleware) => reversedMiddlewares.add(middleware)
                case None => continue
            }
        }

        for (middleware in reversedMiddlewares) {
            match (middleware.afterResponse(currentResponse)) {
                case JsonRpcResult.Success(modifiedResponse) => currentResponse = modifiedResponse
                case err => return err
            }
        }

        JsonRpcResult.Success(currentResponse)
    }

    // Process error through middleware chain
    public func processError(error: JsonRpcError, context: RequestContext): JsonRpcResult<JsonRpcError> {
        var currentError = error

        for (middleware in middlewares) {
            match (middleware.onError(currentError, context)) {
                case JsonRpcResult.Success(modifiedError) => currentError = modifiedError
                case err =>
                    // If middleware fails during error processing, log and continue
                    let errorMsg = match (err.getErrorMessage()) {
                        case Some(msg) => msg
                        case None => "Unknown error"
                    }
                    println("Middleware '${middleware.getName()}' failed during error processing: ${errorMsg}")
            }
        }

        JsonRpcResult.Success(currentError)
    }

    // Get middleware count
    public func size(): UInt32 {
        UInt32(middlewares.size)
    }

    // Clear all middleware
    public func clear(): Unit {
        middlewares.clear()
    }

    // Sort middlewares by priority
    func sortMiddlewaresByPriority(): Unit {
        // Simple bubble sort implementation (could be optimized)
        for (i in 0..middlewares.size) {
            for (j in 0..(middlewares.size - i - 1)) {
                match (middlewares.get(j)) {
                    case Some(middleware1) => match (middlewares.get(j + 1)) {
                        case Some(middleware2) =>
                            if (middleware1.getPriority() > middleware2.getPriority()) {
                                // Swap elements
                                middlewares[j] = middleware2
                                middlewares[j + 1] = middleware1
                            }
                        case None => continue
                    }
                    case None => continue
                }
            }
        }
    }
}

// Base middleware class with default implementations
public abstract class BaseMiddleware <: Middleware {
    protected let name: String
    protected let priority: Int32

    protected init(name: String, priority!: Int32 = 1000) {
        this.name = name
        this.priority = priority
    }

    public func getName(): String {
        name
    }

    public func getPriority(): Int32 {
        priority
    }

    // Default implementation - no modification
    public open func beforeRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcRequest> {
        JsonRpcResult.Success(request)
    }

    // Default implementation - no modification
    public open func afterResponse(response: JsonRpcResponse): JsonRpcResult<JsonRpcResponse> {
        JsonRpcResult.Success(response)
    }

    // Default implementation - no modification
    public open func onError(error: JsonRpcError, context: RequestContext): JsonRpcResult<JsonRpcError> {
        JsonRpcResult.Success(error)
    }
}

// Logging middleware for debugging and monitoring
public class LoggingMiddleware <: BaseMiddleware {
    let logRequests: Bool
    let logResponses: Bool
    let logErrors: Bool

    public init(logRequests!: Bool = true, logResponses!: Bool = true, logErrors!: Bool = true) {
        super("LoggingMiddleware", priority: 100) // High priority
        this.logRequests = logRequests
        this.logResponses = logResponses
        this.logErrors = logErrors
    }

    public func beforeRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcRequest> {
        if (logRequests) {
            println("JSON-RPC Request: ${request.method} (id: ${request.id})")
        }
        JsonRpcResult.Success(request)
    }

    public func afterResponse(response: JsonRpcResponse): JsonRpcResult<JsonRpcResponse> {
        if (logResponses) {
            if (response.isSuccess()) {
                println("JSON-RPC Response: Success (id: ${response.id})")
            } else {
                println("JSON-RPC Response: Error (id: ${response.id})")
            }
        }
        JsonRpcResult.Success(response)
    }

    public func onError(error: JsonRpcError, context: RequestContext): JsonRpcResult<JsonRpcError> {
        if (logErrors) {
            println("JSON-RPC Error in ${context.method}: [${error.getCode()}] ${error.getMessage()}")
        }
        JsonRpcResult.Success(error)
    }
}

// Validation middleware for additional request validation
public class ValidationMiddleware <: BaseMiddleware {
    let maxParamsSize: Option<UInt64>
    let allowedMethods: Option<ArrayList<String>>

    public init(maxParamsSize!: Option<UInt64> = None, allowedMethods!: Option<ArrayList<String>> = None) {
        super("ValidationMiddleware", priority: 50) // Higher than normal priority
        this.maxParamsSize = maxParamsSize
        this.allowedMethods = allowedMethods
    }

    public func beforeRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcRequest> {
        // Check if method is allowed
        match (allowedMethods) {
            case Some(methods) =>
                if (!methods.contains(request.method)) {
                    return JsonRpcResult.ProtocolError(JsonRpcError.methodNotFound(request.method))
                }
            case None => ()
        }

        // Check parameter size
        match (maxParamsSize) {
            case Some(maxSize) => match (request.params) {
                case Some(params) =>
                    let paramsStr = params.toString()
                    if (UInt64(paramsStr.size) > maxSize) {
                        return JsonRpcResult.ProtocolError(JsonRpcError.invalidParams(message: "Parameters too large"))
                    }
                case None => ()
            }
            case None => ()
        }

        JsonRpcResult.Success(request)
    }
}

// Timing middleware for performance monitoring
public class TimingMiddleware <: BaseMiddleware {
    let requestTimes: HashMap<RequestId, Int64> = HashMap<RequestId, Int64>()

    public init() {
        super("TimingMiddleware", priority: 10) // Low priority - measure everything
    }

    public func beforeRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcRequest> {
        // Record start time (placeholder - would use actual system time)
        requestTimes[request.id] = getCurrentTimestamp()
        JsonRpcResult.Success(request)
    }

    public func afterResponse(response: JsonRpcResponse): JsonRpcResult<JsonRpcResponse> {
        match (requestTimes.get(response.id)) {
            case Some(startTime) =>
                let endTime = getCurrentTimestamp()
                let duration = endTime - startTime
                println("Request ${response.id} took ${duration}ms")
                requestTimes.remove(response.id)
            case None => ()
        }
        JsonRpcResult.Success(response)
    }

    // Placeholder for getting current timestamp
    func getCurrentTimestamp(): Int64 {
        // In real implementation, this would get actual system timestamp
        0
    }
}
