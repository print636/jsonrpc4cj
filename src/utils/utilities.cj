package jsonrpc.utils

import std.collection.*
import std.time.*
import stdx.encoding.json.*
import jsonrpc.core.*

// ID generator utility for creating request IDs
public class IdGenerator {
    var counter: UInt64 = 1
    let prefix: String

    public init(prefix!: String = "") {
        this.prefix = prefix
    }

    // Generate next numeric ID
    public func nextNumericId(): RequestId {
        let id = counter
        counter += 1
        RequestId.NumberId(Int64(id))
    }

    // Generate next string ID with prefix
    public func nextStringId(): RequestId {
        let id = counter
        counter += 1
        if (prefix.size > 0) {
            RequestId.StringId("${prefix}-${id}")
        } else {
            RequestId.StringId("${id}")
        }
    }

    // Generate UUID-like string ID (simplified implementation)
    public func nextUuidId(): RequestId {
        let id = counter
        counter += 1
        let uuid = generateSimpleUuid(id)
        RequestId.StringId(uuid)
    }

    // Reset counter
    public func reset(): Unit {
        counter = 1
    }

    // Get current counter value
    public func getCurrentCounter(): UInt64 {
        counter
    }

    // Simple UUID generation (not cryptographically secure)
    func generateSimpleUuid(seed: UInt64): String {
        let hex1 = "${Int64(seed)}"
        let hex2 = "${Int64(seed * 31)}"
        let hex3 = "${Int64(seed * 37)}"
        let hex4 = "${Int64(seed * 41)}"
        let s1 = if (hex1.size >= 8) {
            hex1[..8]
        } else {
            hex1
        }
        let s2 = if (hex2.size >= 4) {
            hex2[..4]
        } else {
            hex2
        }
        let s3 = if (hex3.size >= 4) {
            hex3[..4]
        } else {
            hex3
        }
        let s4 = if (hex4.size >= 4) {
            hex4[..4]
        } else {
            hex4
        }
        let s5 = if (hex1.size >= 12) {
            hex1[..12]
        } else {
            hex1
        }
        "${s1}-${s2}-${s3}-${s4}-${s5}"
    }
}

// Batch processor utility for handling large batches efficiently
public class BatchProcessor {
    let maxBatchSize: UInt32
    let processingDelay: Duration

    public init(maxBatchSize!: UInt32 = 100, processingDelay!: Duration = Duration.millisecond * 10) {
        this.maxBatchSize = maxBatchSize
        this.processingDelay = processingDelay
    }

    // Split large batch into smaller batches
    public func splitBatch<T>(items: ArrayList<T>): ArrayList<ArrayList<T>> {
        var batches = ArrayList<ArrayList<T>>()
        var currentBatch = ArrayList<T>()

        for (item in items) {
            currentBatch.add(item)

            if (UInt32(currentBatch.size) >= maxBatchSize) {
                batches.add(currentBatch)
                currentBatch = ArrayList<T>()
            }
        }

        // Add remaining items if any
        if (currentBatch.size > 0) {
            batches.add(currentBatch)
        }

        return batches
    }

    // Process items in batches with callback
    public func processBatches<T, R>(items: ArrayList<T>, processor: (ArrayList<T>) -> JsonRpcResult<ArrayList<R>>): JsonRpcResult<ArrayList<R>> {
        let batches = splitBatch(items)
        var results = ArrayList<R>()

        for (batch in batches) {
            match (processor(batch)) {
                case JsonRpcResult.Success(batchResults) => for (result in batchResults) {
                    results.add(result)
                }

                // Small delay between batches to prevent overwhelming
                // Thread.sleep(processingDelay) // 暂时注释掉，后续实现
                case err => return JsonRpcResult.TransportError(
                    TransportErrorType.ConnectionError("Batch processing failed"))
            }
        }

        JsonRpcResult.Success(results)
    }

    // Merge multiple batch results
    public func mergeBatchResults<T>(batches: ArrayList<ArrayList<T>>): ArrayList<T> {
        var merged = ArrayList<T>()
        for (batch in batches) {
            for (item in batch) {
                merged.add(item)
            }
        }
        return merged
    }
}

// Request/Response matcher utility
public class RequestResponseMatcher {
    let pendingRequests: HashMap<RequestId, JsonRpcRequest> = HashMap<RequestId, JsonRpcRequest>()
    let responseHandlers: HashMap<RequestId, (JsonRpcRequest, JsonRpcResponse) -> Unit> = HashMap<RequestId, (JsonRpcRequest,
            JsonRpcResponse) -> Unit>()
    let timeoutHandlers: HashMap<RequestId, (JsonRpcRequest) -> Unit> = HashMap<RequestId, (JsonRpcRequest) -> Unit>()
    let requestTimestamps: HashMap<RequestId, Int64> = HashMap<RequestId, Int64>()

    public init() {}

    // Register a request for matching
    public func registerRequest(request: JsonRpcRequest, responseHandler: (JsonRpcRequest, JsonRpcResponse) -> Unit,
        timeoutHandler: (JsonRpcRequest) -> Unit): Unit {
        pendingRequests[request.id] = request
        responseHandlers[request.id] = responseHandler
        timeoutHandlers[request.id] = timeoutHandler
        requestTimestamps[request.id] = getCurrentTimestamp()
    }

    // Match incoming response with pending request
    public func matchResponse(response: JsonRpcResponse): Bool {
        match (pendingRequests.get(response.id)) {
            case Some(request) => match (responseHandlers.get(response.id)) {
                case Some(handler) =>
                    handler(request, response)
                    cleanupRequest(response.id)
                    return true
                case None => return false
            }
            case None => return false
        }
    }

    // Check for timed out requests
    public func checkTimeouts(timeoutMs: Int64): ArrayList<RequestId> {
        let currentTime = getCurrentTimestamp()
        var timedOutIds = ArrayList<RequestId>()

        for ((id, timestamp) in requestTimestamps) {
            if ((currentTime - timestamp) > timeoutMs) {
                timedOutIds.add(id)
            }
        }

        // Handle timeouts
        for (id in timedOutIds) {
            match (pendingRequests.get(id)) {
                case Some(request) => match (timeoutHandlers.get(id)) {
                    case Some(handler) => handler(request)
                    case None => ()
                }
                case None => ()
            }
            cleanupRequest(id)
        }

        return timedOutIds
    }

    // Get pending request count
    public func getPendingCount(): UInt32 {
        UInt32(pendingRequests.size)
    }

    // Clear all pending requests
    public func clear(): Unit {
        pendingRequests.clear()
        responseHandlers.clear()
        timeoutHandlers.clear()
        requestTimestamps.clear()
    }

    // Cleanup request by ID
    func cleanupRequest(id: RequestId): Unit {
        pendingRequests.remove(id)
        responseHandlers.remove(id)
        timeoutHandlers.remove(id)
        requestTimestamps.remove(id)
    }

    // Get current timestamp (placeholder)
    func getCurrentTimestamp(): Int64 {
        // In real implementation, would get actual system timestamp
        0
    }
}

// JSON-RPC protocol validation utility
public class ProtocolValidator {

    // Validate JSON-RPC message structure
    public static func validateMessage(json: JsonValue): JsonRpcResult<Unit> {
        match (json.kind()) {
            case JsonKind.JsObject =>
                let obj = json.asObject().getFields()
                // Check for required "jsonrpc" field
                match (obj.get("jsonrpc")) {
                    case Some(versionJson) => match (versionJson.kind()) {
                        case JsonKind.JsString =>
                            if (versionJson.asString().getValue() != "2.0") {
                                return JsonRpcResult.ValidationError(
                                    "Invalid JSON-RPC version: ${versionJson.asString().getValue()}")
                            }
                        case _ => return JsonRpcResult.ValidationError("jsonrpc field must be a string")
                    }
                    case None => return JsonRpcResult.ValidationError("Missing required jsonrpc field")
                }

                // Check message type based on presence of id and method fields
                let hasId = obj.contains("id")
                let hasMethod = obj.contains("method")
                let hasResult = obj.contains("result")
                let _hasError = obj.contains("error")

                if (hasMethod && hasId) {
                    // Request message
                    return validateRequest(obj)
                } else if (hasMethod && !hasId) {
                    // Notification message
                    return validateNotification(obj)
                } else if (!hasMethod && hasId && (hasResult || _hasError)) {
                    // Response message
                    return validateResponse(obj)
                } else {
                    return JsonRpcResult.ValidationError("Invalid message structure")
                }
            case JsonKind.JsArray => JsonRpcResult.ValidationError("Batch messages should be validated individually")
            case _ => JsonRpcResult.ValidationError("Message must be a JSON object")
        }
    }

    // Validate request message
    static func validateRequest(obj: HashMap<String, JsonValue>): JsonRpcResult<Unit> {
        // Method field validation
        match (obj.get("method")) {
            case Some(methodJson) => match (methodJson.kind()) {
                case JsonKind.JsString =>
                    if (methodJson.asString().getValue().size == 0) {
                        return JsonRpcResult.ValidationError("Method name cannot be empty")
                    }
                case _ => return JsonRpcResult.ValidationError("Method field must be a string")
            }
            case None => return JsonRpcResult.ValidationError("Missing required method field")
        }

        // ID field validation
        match (obj.get("id")) {
            case Some(idJson) => match (idJson.kind()) {
                case JsonKind.JsString => ()
                case JsonKind.JsInt => ()
                case JsonKind.JsFloat => ()
                case JsonKind.JsNull => ()
                case _ => return JsonRpcResult.ValidationError("ID field must be string, number, or null")
            }
            case None => return JsonRpcResult.ValidationError("Missing required id field for request")
        }

        // Params field validation (optional)
        match (obj.get("params")) {
            case Some(paramsJson) => match (paramsJson.kind()) {
                case JsonKind.JsArray => ()
                case JsonKind.JsObject => ()
                case _ => return JsonRpcResult.ValidationError("Params field must be array or object")
            }
            case None => ()
        }

        JsonRpcResult.Success(())
    }

    // Validate notification message
    static func validateNotification(obj: HashMap<String, JsonValue>): JsonRpcResult<Unit> {
        // Method field validation (same as request)
        match (obj.get("method")) {
            case Some(methodJson) => match (methodJson.kind()) {
                case JsonKind.JsString =>
                    if (methodJson.asString().getValue().size == 0) {
                        return JsonRpcResult.ValidationError("Method name cannot be empty")
                    }
                case _ => return JsonRpcResult.ValidationError("Method field must be a string")
            }
            case None => return JsonRpcResult.ValidationError("Missing required method field")
        }

        // Ensure no ID field
        if (obj.contains("id")) {
            return JsonRpcResult.ValidationError("Notification must not have id field")
        }

        // Params field validation (optional, same as request)
        match (obj.get("params")) {
            case Some(paramsJson) => match (paramsJson.kind()) {
                case JsonKind.JsArray => ()
                case JsonKind.JsObject => ()
                case _ => return JsonRpcResult.ValidationError("Params field must be array or object")
            }
            case None => ()
        }

        JsonRpcResult.Success(())
    }

    // Validate response message  
    static func validateResponse(obj: HashMap<String, JsonValue>): JsonRpcResult<Unit> {
        // Must have either result or error, but not both
        let hasResult = obj.contains("result")
        let hasError = obj.contains("error")

        if (!hasResult && !hasError) {
            return JsonRpcResult.ValidationError("Response must have either result or error field")
        }

        if (hasResult && hasError) {
            return JsonRpcResult.ValidationError("Response cannot have both result and error fields")
        }

        // Validate ID field
        match (obj.get("id")) {
            case Some(idJson) => match (idJson.kind()) {
                case JsonKind.JsString => ()
                case JsonKind.JsInt => ()
                case JsonKind.JsFloat => ()
                case JsonKind.JsNull => ()
                case _ => return JsonRpcResult.ValidationError("ID field must be string, number, or null")
            }
            case None => return JsonRpcResult.ValidationError("Missing required id field")
        }

        return JsonRpcResult.Success(())
    }

    // Validate error object
    static func validateError(errorObj: HashMap<String, JsonValue>): JsonRpcResult<Unit> {
        // Code field validation
        match (errorObj.get("code")) {
            case Some(codeJson) => match (codeJson.kind()) {
                case JsonKind.JsInt => ()
                case JsonKind.JsFloat => ()
                case _ => return JsonRpcResult.ValidationError("Error code must be a number")
            }
            case None => return JsonRpcResult.ValidationError("Missing required error code")
        }

        // Message field validation
        match (errorObj.get("message")) {
            case Some(messageJson) => match (messageJson.kind()) {
                case JsonKind.JsString => ()
                case _ => return JsonRpcResult.ValidationError("Error message must be a string")
            }
            case None => return JsonRpcResult.ValidationError("Missing required error message")
        }

        // Data field is optional and can be any type
        JsonRpcResult.Success(())
    }

    // Validate batch message
    public static func validateBatch(json: JsonValue): JsonRpcResult<Unit> {
        match (json.kind()) {
            case JsonKind.JsArray =>
                let messages = json.asArray()
                if (messages.size() == 0) {
                    return JsonRpcResult.ValidationError("Batch cannot be empty")
                }

                for (i in 0..messages.size()) {
                    match (messages.get(i)) {
                        case Some(message) => match (validateMessage(message)) {
                            case JsonRpcResult.Success(_) => ()
                            case err => return err
                        }
                        case None => return JsonRpcResult.ValidationError("Invalid message at index ${i}")
                    }
                }

                JsonRpcResult.Success(())
            case _ => JsonRpcResult.ValidationError("Batch must be a JSON array")
        }
    }
}
