package jsonrpc.codec

import std.collection.*
import stdx.encoding.json.*
import jsonrpc.core.*

// Parser configuration
public struct ParserConfig {
    public let maxDepth: UInt32
    public let maxStringLength: UInt64
    public let strictMode: Bool
    public let allowComments: Bool

    public init(maxDepth!: UInt32 = 64, maxStringLength!: UInt64 = 1_000_000, strictMode!: Bool = true,
        allowComments!: Bool = false) {
        this.maxDepth = maxDepth
        this.maxStringLength = maxStringLength
        this.strictMode = strictMode
        this.allowComments = allowComments
    }
}

// Enhanced JSON-RPC message parser
public class JsonRpcParser {
    let config: ParserConfig

    public init(config!: ParserConfig = ParserConfig()) {
        this.config = config
    }

    // Parse a JSON-RPC message from string
    public func parse(jsonStr: String): JsonRpcResult<JsonRpcMessage> {
        let jsonValue = try {
            JsonValue.fromStr(jsonStr)
        } catch (e: Exception) {
            return JsonRpcResult.ParseError("Invalid JSON: ${e}")
        }

        return parseFromJsonValue(jsonValue)
    }

    // Parse a JSON-RPC message from JsonValue
    public func parseFromJsonValue(json: JsonValue): JsonRpcResult<JsonRpcMessage> {
        match (json.kind()) {
            case JsonKind.JsObject => ()
            case _ => return JsonRpcResult.ValidationError("JSON-RPC message must be an object")
        }

        let obj = json.asObject()
        let fields = obj.getFields()

        // Check for jsonrpc field
        match (fields.get("jsonrpc")) {
            case Some(versionJson) => match (versionJson.kind()) {
                case JsonKind.JsString =>
                    if (!JsonRpcProtocol.validateVersion(versionJson.asString().getValue())) {
                        return JsonRpcResult.ValidationError("Invalid jsonrpc version, must be '2.0'")
                    }
                case _ => return JsonRpcResult.ValidationError("jsonrpc field must be a string")
            }
            case None => return JsonRpcResult.ValidationError("Missing 'jsonrpc' field")
        }

        // Determine message type and parse accordingly
        return determineAndParseMessage(json, fields)
    }

    // Determine message type and parse
    func determineAndParseMessage(json: JsonValue, fields: HashMap<String, JsonValue>): JsonRpcResult<JsonRpcMessage> {
        // Check for method field (indicates request or notification)
        match (fields.get("method")) {
            case Some(methodJson) =>
                match (methodJson.kind()) {
                    case JsonKind.JsString => ()
                    case _ => return JsonRpcResult.ValidationError("method field must be a string")
                }

                // Check if this is a request (has id) or notification (no id)
                if (fields.contains("id")) {
                    // This is a request
                    match (JsonRpcRequest.from(json)) {
                        case JsonRpcResult.Success(req) => match (req.validate()) {
                            case JsonRpcResult.Success(_) => JsonRpcResult.Success(JsonRpcMessage.Request(req))
                            case JsonRpcResult.ValidationError(msg) => JsonRpcResult.ValidationError(msg)
                            case JsonRpcResult.ParseError(msg) => JsonRpcResult.ParseError(msg)
                            case JsonRpcResult.ProtocolError(err) => JsonRpcResult.ProtocolError(err)
                            case JsonRpcResult.TransportError(err) => JsonRpcResult.TransportError(err)
                        }
                        case JsonRpcResult.ValidationError(msg) => JsonRpcResult.ValidationError(msg)
                        case JsonRpcResult.ParseError(msg) => JsonRpcResult.ParseError(msg)
                        case JsonRpcResult.ProtocolError(err) => JsonRpcResult.ProtocolError(err)
                        case JsonRpcResult.TransportError(err) => JsonRpcResult.TransportError(err)
                    }
                } else {
                    // This is a notification
                    match (JsonRpcNotification.from(json)) {
                        case JsonRpcResult.Success(notif) => JsonRpcResult.Success(JsonRpcMessage.Notification(notif))
                        case JsonRpcResult.ValidationError(msg) => JsonRpcResult.ValidationError(msg)
                        case JsonRpcResult.ParseError(msg) => JsonRpcResult.ParseError(msg)
                        case JsonRpcResult.ProtocolError(err) => JsonRpcResult.ProtocolError(err)
                        case JsonRpcResult.TransportError(err) => JsonRpcResult.TransportError(err)
                    }
                }
            case None =>
                // This should be a response (has result or error, and id)
                if (!fields.contains("id")) {
                    return JsonRpcResult.ValidationError("Response must have an id field")
                }

                let hasResult = fields.contains("result")
                let hasError = fields.contains("error")

                if (!hasResult && !hasError) {
                    return JsonRpcResult.ValidationError("Response must have either result or error field")
                }

                if (hasResult && hasError) {
                    return JsonRpcResult.ValidationError("Response cannot have both result and error fields")
                }

                match (JsonRpcResponse.from(json)) {
                    case JsonRpcResult.Success(resp) => JsonRpcResult.Success(JsonRpcMessage.Response(resp))
                    case JsonRpcResult.ValidationError(msg) => JsonRpcResult.ValidationError(msg)
                    case JsonRpcResult.ParseError(msg) => JsonRpcResult.ParseError(msg)
                    case JsonRpcResult.ProtocolError(err) => JsonRpcResult.ProtocolError(err)
                    case JsonRpcResult.TransportError(err) => JsonRpcResult.TransportError(err)
                }
        }
    }

    // Parse batch messages
    public func parseBatch(jsonStr: String): JsonRpcResult<ArrayList<JsonRpcMessage>> {
        let jsonValue = try {
            JsonValue.fromStr(jsonStr)
        } catch (e: Exception) {
            return JsonRpcResult<ArrayList<JsonRpcMessage>>.ParseError("Invalid JSON: ${e}")
        }

        match (jsonValue.kind()) {
            case JsonKind.JsArray => ()
            case _ =>
                // Single message - wrap in array for consistency
                match (parseFromJsonValue(jsonValue)) {
                case JsonRpcResult.Success(msg) =>
                    let messages = ArrayList<JsonRpcMessage>()
                    messages.add(msg)
                    return JsonRpcResult.Success(messages)
                case err =>
                    let messages = ArrayList<JsonRpcMessage>()
                    return JsonRpcResult.ParseError("Failed to parse single message")
            }
        }

        let batch = jsonValue.asArray()
        if (batch.size() == 0) {
            return JsonRpcResult<ArrayList<JsonRpcMessage>>.ValidationError("Batch request cannot be empty")
        }

        var messages = ArrayList<JsonRpcMessage>()

        for (i in 0..batch.size()) {
            match (batch.get(i)) {
                case Some(item) => match (parseFromJsonValue(item)) {
                    case JsonRpcResult.Success(msg) => messages.add(msg)
                    case err => return JsonRpcResult.ParseError("Failed to parse message in batch")
                }
                case None => return JsonRpcResult.ValidationError("Invalid item in batch at index ${i}")
            }
        }

        return JsonRpcResult.Success(messages)
    }

    // Validation methods
    public func validateRequest(json: JsonValue): JsonRpcResult<Unit> {
        match (JsonRpcRequest.from(json)) {
            case JsonRpcResult.Success(req) => req.validate()
            case err => return JsonRpcResult.ValidationError("Invalid request validation")
        }
    }

    public func validateResponse(json: JsonValue): JsonRpcResult<Unit> {
        match (JsonRpcResponse.from(json)) {
            case JsonRpcResult.Success(_) => JsonRpcResult.Success(())
            case err => return JsonRpcResult.ValidationError("Invalid response validation")
        }
    }

    public func validateNotification(json: JsonValue): JsonRpcResult<Unit> {
        match (JsonRpcNotification.from(json)) {
            case JsonRpcResult.Success(_) => JsonRpcResult.Success(())
            case err => return JsonRpcResult.ValidationError("Invalid notification validation")
        }
    }

    // Factory methods for creating standard responses
    public static func createSuccessResponse(result: JsonValue, id: RequestId): JsonRpcResponse {
        JsonRpcResponse.success(id, result)
    }

    public static func createErrorResponse(error: JsonRpcError, id: RequestId): JsonRpcResponse {
        JsonRpcResponse.errorResponse(id, error)
    }

    public static func createMethodNotFoundResponse(id: RequestId): JsonRpcResponse {
        createErrorResponse(JsonRpcError.methodNotFound(""), id)
    }

    public static func createInvalidParamsResponse(id: RequestId): JsonRpcResponse {
        createErrorResponse(JsonRpcError.invalidParams(), id)
    }

    public static func createInternalErrorResponse(id: RequestId, message!: String = "Internal error"): JsonRpcResponse {
        createErrorResponse(JsonRpcError.internalError(message: message), id)
    }

    public static func createParseErrorResponse(): JsonRpcResponse {
        JsonRpcResponse.errorResponse(RequestId.NullId, JsonRpcError.parseError())
    }

    public static func createInvalidRequestResponse(): JsonRpcResponse {
        JsonRpcResponse.errorResponse(RequestId.NullId, JsonRpcError.invalidRequest())
    }
}
