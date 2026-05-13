package jsonrpc.core

import stdx.encoding.json.*

// Enhanced JSON-RPC error system
public enum JsonRpcError {
    // Standard JSON-RPC errors
    | ParseError(String) // -32700
    | InvalidRequest(String) // -32600
    | MethodNotFound(String) // -32601
    | InvalidParams(String) // -32602
    | InternalError(String) // -32603

    // Custom errors
    | CustomError(Int64, String, Option<JsonValue>)

    // Get error code according to JSON-RPC 2.0 specification
    public func getCode(): Int64 {
        match (this) {
            case ParseError(_) => -32700
            case InvalidRequest(_) => -32600
            case MethodNotFound(_) => -32601
            case InvalidParams(_) => -32602
            case InternalError(_) => -32603
            case CustomError(code, _, _) => code
        }
    }

    // Get error message
    public func getMessage(): String {
        match (this) {
            case ParseError(msg) => msg
            case InvalidRequest(msg) => msg
            case MethodNotFound(msg) => msg
            case InvalidParams(msg) => msg
            case InternalError(msg) => msg
            case CustomError(_, msg, _) => msg
        }
    }

    // Get error data (if any)
    public func getData(): Option<JsonValue> {
        match (this) {
            case CustomError(_, _, data) => data
            case _ => None
        }
    }

    // Convert to JSON-RPC error object
    public func toJsonValue(): JsonValue {
        var obj = JsonObject()
        obj.put("code", JsonInt(getCode()))
        obj.put("message", JsonString(getMessage()))
        if (let Some(data) <- getData()) {
            obj.put("data", data)
        }
        return obj
    }

    // Parse from JSON-RPC error object
    public static func from(json: JsonValue): Option<JsonRpcError> {
        match (json.kind()) {
            case JsonKind.JsObject => ()
            case _ => return None
        }

        let obj = json.asObject()
        let fields = obj.getFields()

        let codeOpt = fields.get("code")
        let messageOpt = fields.get("message")

        match (codeOpt) {
            case Some(codeJson) => match (messageOpt) {
                case Some(messageJson) =>
                    match (codeJson.kind()) {
                        case JsonKind.JsInt => ()
                        case JsonKind.JsFloat => ()
                        case _ => return None
                    }
                    match (messageJson.kind()) {
                        case JsonKind.JsString => ()
                        case _ => return None
                    }

                    let code = if (let JsonKind.JsInt <- codeJson.kind()) {
                        codeJson.asInt().getValue()
                    } else {
                        Int64(codeJson.asFloat().getValue())
                    }
                    let message = messageJson.asString().getValue()
                    let data = fields.get("data")

                    // Match standard error codes
                    match (code) {
                        case -32700 => Some(ParseError(message))
                        case -32600 => Some(InvalidRequest(message))
                        case -32601 => Some(MethodNotFound(message))
                        case -32602 => Some(InvalidParams(message))
                        case -32603 => Some(InternalError(message))
                        case _ => Some(CustomError(code, message, data))
                    }
                case None => None
            }
            case None => None
        }
    }

    // Factory methods for standard errors
    public static func parseError(message!: String = "Parse error"): JsonRpcError {
        ParseError(message)
    }

    public static func invalidRequest(message!: String = "Invalid Request"): JsonRpcError {
        InvalidRequest(message)
    }

    public static func methodNotFound(method: String): JsonRpcError {
        MethodNotFound("Method not found: ${method}")
    }

    public static func invalidParams(message!: String = "Invalid params"): JsonRpcError {
        InvalidParams(message)
    }

    public static func internalError(message!: String = "Internal error"): JsonRpcError {
        InternalError(message)
    }

    public static func custom(code: Int64, message: String, data!: Option<JsonValue> = None): JsonRpcError {
        CustomError(code, message, data)
    }
}

// JSON-RPC exception classes
public class JsonRpcException <: Exception {
    public let error: JsonRpcError

    public init(error: JsonRpcError) {
        super("JSON-RPC Error [${error.getCode()}]: ${error.getMessage()}")
        this.error = error
    }

    public func getError(): JsonRpcError {
        error
    }
}

public class TransportException <: Exception {
    public let transportError: TransportErrorType

    public init(error: TransportErrorType) {
        super(error.toString())
        this.transportError = error
    }

    public func getTransportError(): TransportErrorType {
        transportError
    }
}
