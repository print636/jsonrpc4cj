package jsonrpc.core

import stdx.encoding.json.*

// JSON-RPC 2.0 Request ID - can be string, number, or null
public enum RequestId <: ToString & Hashable & Equatable<RequestId> {
    | StringId(String)
    | NumberId(Int64)
    | NullId

    public func toString(): String {
        match (this) {
            case StringId(s) => "\"${s}\""
            case NumberId(n) => "${n}"
            case NullId => "null"
        }
    }

    public func hashCode(): Int64 {
        match (this) {
            case StringId(s) => s.hashCode()
            case NumberId(n) => n.hashCode()
            case NullId => 0
        }
    }

    public func op_eq(other: RequestId): Bool {
        match (this) {
            case StringId(s) => match (other) {
                case StringId(otherS) => s == otherS
                case _ => false
            }
            case NumberId(n) => match (other) {
                case NumberId(otherN) => n == otherN
                case _ => false
            }
            case NullId => match (other) {
                case NullId => true
                case _ => false
            }
        }
    }

    // Implementation of Equatable interface
    public operator func ==(other: RequestId): Bool {
        op_eq(other)
    }

    public func toJsonValue(): JsonValue {
        match (this) {
            case StringId(s) => JsonString(s)
            case NumberId(n) => JsonInt(n)
            case NullId => JsonNull()
        }
    }

    public static func from(json: JsonValue): Option<RequestId> {
        match (json.kind()) {
            case JsonKind.JsString => Some(StringId(json.asString().getValue()))
            case JsonKind.JsInt => Some(NumberId(json.asInt().getValue()))
            case JsonKind.JsFloat => Some(NumberId(Int64(json.asFloat().getValue())))
            case JsonKind.JsNull => Some(NullId)
            case _ => None
        }
    }
}

// JSON-RPC 2.0 Request message
public struct JsonRpcRequest {
    public let jsonrpc: String = "2.0"
    public let method: String
    public let params: Option<JsonValue>
    public let id: RequestId

    public init(id: RequestId, method: String, params: Option<JsonValue>) {
        this.method = method
        this.params = params
        this.id = id
    }

    public func toJsonValue(): JsonValue {
        var obj = JsonObject()
        obj.put("jsonrpc", JsonString("2.0"))
        obj.put("method", JsonString(method))
        if (let Some(p) <- params) {
            obj.put("params", p)
        }
        obj.put("id", id.toJsonValue())
        return obj
    }

    public func toString(): String {
        return toJsonValue().toString()
    }

    // Enhanced parsing with better error handling
    public static func from(json: JsonValue): JsonRpcResult<JsonRpcRequest> {
        match (json.kind()) {
            case JsonKind.JsObject => ()
            case _ => return JsonRpcResult.ValidationError("Request must be a JSON object")
        }
        let obj = json.asObject()
        let fields = obj.getFields()

        // Check jsonrpc version
        match (fields.get("jsonrpc")) {
            case Some(versionJson) => match (versionJson.kind()) {
                case JsonKind.JsString =>
                    if (versionJson.asString().getValue() != "2.0") {
                        return JsonRpcResult.ValidationError("Invalid jsonrpc version, must be '2.0'")
                    }
                case _ => return JsonRpcResult.ValidationError("jsonrpc field must be a string")
            }
            case None => return JsonRpcResult.ValidationError("Missing 'jsonrpc' field")
        }

        // Check method
        match (fields.get("method")) {
            case Some(methodJson) =>
                match (methodJson.kind()) {
                    case JsonKind.JsString => ()
                    case _ => return JsonRpcResult.ValidationError("method field must be a string")
                }

                // Check id
                match (fields.get("id")) {
                    case Some(idJson) => match (RequestId.from(idJson)) {
                        case Some(id) =>
                            let method = methodJson.asString().getValue()
                            let params = fields.get("params")
                            return JsonRpcResult.Success(JsonRpcRequest(id, method, params))
                        case None => return JsonRpcResult.ValidationError("Invalid id field")
                    }
                    case None => return JsonRpcResult.ValidationError("Missing 'id' field for request")
                }
            case None => return JsonRpcResult.ValidationError("Missing 'method' field")
        }
    }

    // Validation method
    public func validate(): JsonRpcResult<Unit> {
        if (method.isEmpty()) {
            return JsonRpcResult.ValidationError("Method name cannot be empty")
        }

        // Method names starting with "rpc." are reserved
        if (method.startsWith("rpc.") && !method.startsWith("rpc.discover")) {
            return JsonRpcResult.ValidationError("Method names starting with 'rpc.' are reserved")
        }

        return JsonRpcResult.Success(())
    }
}

// JSON-RPC 2.0 Response message
public struct JsonRpcResponse {
    public let jsonrpc: String = "2.0"
    public let result: Option<JsonValue>
    public let error: Option<JsonRpcError>
    public let id: RequestId

    public init(id: RequestId, result: Option<JsonValue>, error: Option<JsonRpcError>) {
        this.result = result
        this.error = error
        this.id = id
    }

    // Factory method for success response
    public static func success(id: RequestId, result: JsonValue): JsonRpcResponse {
        JsonRpcResponse(id, Some(result), None)
    }

    // Factory method for error response  
    public static func errorResponse(id: RequestId, error: JsonRpcError): JsonRpcResponse {
        JsonRpcResponse(id, None, Some(error))
    }

    public func toJsonValue(): JsonValue {
        var obj = JsonObject()
        obj.put("jsonrpc", JsonString("2.0"))
        if (let Some(r) <- result) {
            obj.put("result", r)
        }
        if (let Some(e) <- error) {
            obj.put("error", e.toJsonValue())
        }
        obj.put("id", id.toJsonValue())
        return obj
    }

    public func toString(): String {
        return toJsonValue().toString()
    }

    // Check if response is successful
    public func isSuccess(): Bool {
        match (result) {
            case Some(_) => true
            case None => false
        }
    }

    // Check if response is an error
    public func isError(): Bool {
        match (error) {
            case Some(_) => true
            case None => false
        }
    }

    // Enhanced parsing with better error handling
    public static func from(json: JsonValue): JsonRpcResult<JsonRpcResponse> {
        match (json.kind()) {
            case JsonKind.JsObject => ()
            case _ => return JsonRpcResult.ValidationError("Response must be a JSON object")
        }
        let obj = json.asObject()
        let fields = obj.getFields()

        // Check jsonrpc version
        match (fields.get("jsonrpc")) {
            case Some(versionJson) => match (versionJson.kind()) {
                case JsonKind.JsString =>
                    if (versionJson.asString().getValue() != "2.0") {
                        return JsonRpcResult.ValidationError("Invalid jsonrpc version, must be '2.0'")
                    }
                case _ => return JsonRpcResult.ValidationError("jsonrpc field must be a string")
            }
            case None => return JsonRpcResult.ValidationError("Missing 'jsonrpc' field")
        }

        // Check id
        match (fields.get("id")) {
            case Some(idJson) => match (RequestId.from(idJson)) {
                case Some(id) =>
                    let result = fields.get("result")
                    let errorJson = fields.get("error")

                    // Validate that exactly one of result or error is present
                    let hasResult = result.isSome()
                    let hasError = errorJson.isSome()

                    if (!hasResult && !hasError) {
                        return JsonRpcResult.ValidationError("Response must have either result or error field")
                    }

                    if (hasResult && hasError) {
                        return JsonRpcResult.ValidationError("Response cannot have both result and error fields")
                    }

                    let error = match (errorJson) {
                        case Some(e) => JsonRpcError.from(e)
                        case None => None<JsonRpcError>
                    }

                    return JsonRpcResult.Success(JsonRpcResponse(id, result, error))
                case None => return JsonRpcResult.ValidationError("Invalid id field")
            }
            case None => return JsonRpcResult.ValidationError("Missing 'id' field")
        }
    }
}

// JSON-RPC 2.0 Notification message (no id)
public struct JsonRpcNotification {
    public let jsonrpc: String = "2.0"
    public let method: String
    public let params: Option<JsonValue>

    public init(method: String, params: Option<JsonValue>) {
        this.method = method
        this.params = params
    }

    public func toJsonValue(): JsonValue {
        var obj = JsonObject()
        obj.put("jsonrpc", JsonString("2.0"))
        obj.put("method", JsonString(method))
        if (let Some(p) <- params) {
            obj.put("params", p)
        }
        return obj
    }

    public func toString(): String {
        return toJsonValue().toString()
    }

    // Enhanced parsing with better error handling
    public static func from(json: JsonValue): JsonRpcResult<JsonRpcNotification> {
        match (json.kind()) {
            case JsonKind.JsObject => ()
            case _ => return JsonRpcResult.ValidationError("Notification must be a JSON object")
        }
        let obj = json.asObject()
        let fields = obj.getFields()

        // Check jsonrpc version
        match (fields.get("jsonrpc")) {
            case Some(versionJson) => match (versionJson.kind()) {
                case JsonKind.JsString =>
                    if (versionJson.asString().getValue() != "2.0") {
                        return JsonRpcResult.ValidationError("Invalid jsonrpc version, must be '2.0'")
                    }
                case _ => return JsonRpcResult.ValidationError("jsonrpc field must be a string")
            }
            case None => return JsonRpcResult.ValidationError("Missing 'jsonrpc' field")
        }

        // Check method
        match (fields.get("method")) {
            case Some(methodJson) =>
                match (methodJson.kind()) {
                    case JsonKind.JsString => ()
                    case _ => return JsonRpcResult.ValidationError("method field must be a string")
                }

                // Notification should NOT have id field
                if (fields.contains("id")) {
                    return JsonRpcResult.ValidationError("Notification cannot have an id field")
                }

                let method = methodJson.asString().getValue()
                let params = fields.get("params")

                return JsonRpcResult.Success(JsonRpcNotification(method, params))
            case None => return JsonRpcResult.ValidationError("Missing 'method' field")
        }
    }
}

// Unified message type
public enum JsonRpcMessage {
    | Request(JsonRpcRequest)
    | Response(JsonRpcResponse)
    | Notification(JsonRpcNotification)

    public func toString(): String {
        match (this) {
            case Request(req) => req.toString()
            case Response(resp) => resp.toString()
            case Notification(notif) => notif.toString()
        }
    }

    public func toJsonValue(): JsonValue {
        match (this) {
            case Request(req) => req.toJsonValue()
            case Response(resp) => resp.toJsonValue()
            case Notification(notif) => notif.toJsonValue()
        }
    }

    // Get message type for easier handling
    public func getType(): MessageType {
        match (this) {
            case Request(_) => MessageType.Request
            case Response(_) => MessageType.Response
            case Notification(_) => MessageType.Notification
        }
    }
}

// Message type enumeration
public enum MessageType {
    | Request
    | Response
    | Notification
}
