package jsonrpc.core

import stdx.encoding.json.*
import std.collection.*
import std.time.*

// Protocol-level utilities and constants
public class JsonRpcProtocol {
    public static let VERSION: String = "2.0"
    public static let CONTENT_TYPE: String = "application/json"

    // Standard error codes
    public static let PARSE_ERROR: Int64 = -32700
    public static let INVALID_REQUEST: Int64 = -32600
    public static let METHOD_NOT_FOUND: Int64 = -32601
    public static let INVALID_PARAMS: Int64 = -32602
    public static let INTERNAL_ERROR: Int64 = -32603

    // Server error code range (reserved)
    public static let SERVER_ERROR_MIN: Int64 = -32099
    public static let SERVER_ERROR_MAX: Int64 = -32000

    // Validate if error code is in reserved range
    public static func isReservedErrorCode(code: Int64): Bool {
        (code >= SERVER_ERROR_MIN && code <= SERVER_ERROR_MAX) || code == PARSE_ERROR || code == INVALID_REQUEST ||
            code == METHOD_NOT_FOUND || code == INVALID_PARAMS || code == INTERNAL_ERROR
    }

    // Check if method name is reserved
    public static func isReservedMethod(method: String): Bool {
        method.startsWith("rpc.") && !method.startsWith("rpc.discover")
    }

    // Validate JSON-RPC version
    public static func validateVersion(version: String): Bool {
        version == VERSION
    }
}

// Request context for middleware and error handling
public struct RequestContext {
    public let requestId: RequestId
    public let method: String
    public let timestamp: Int64 // Unix timestamp
    public let metadata: HashMap<String, JsonValue>

    public init(requestId: RequestId, method: String) {
        this.requestId = requestId
        this.method = method
        this.timestamp = RequestContext.getCurrentTimestamp()
        this.metadata = HashMap<String, JsonValue>()
    }

    public init(requestId: RequestId, method: String, metadata: HashMap<String, JsonValue>) {
        this.requestId = requestId
        this.method = method
        this.timestamp = RequestContext.getCurrentTimestamp()
        this.metadata = metadata
    }

    // Add metadata
    public func setMetadata(key: String, value: JsonValue): Unit {
        metadata[key] = value
    }

    // Get metadata
    public func getMetadata(key: String): Option<JsonValue> {
        metadata.get(key)
    }

    // Get current timestamp (placeholder implementation)
    static func getCurrentTimestamp(): Int64 {
        // In real implementation, this would get actual system timestamp
        0
    }
}

// Connection status for transport layer
public enum ConnectionStatus {
    | Connected
    | Connecting
    | Disconnected
    | Error(String)

    public func isConnected(): Bool {
        match (this) {
            case Connected => true
            case _ => false
        }
    }

    public func toString(): String {
        match (this) {
            case Connected => "Connected"
            case Connecting => "Connecting"
            case Disconnected => "Disconnected"
            case Error(msg) => "Error: ${msg}"
        }
    }
}

// Transport information
public struct TransportInfo {
    public let transportType: String
    public let isReliable: Bool
    public let supportsAsync: Bool
    public let maxMessageSize: Option<UInt64>

    public init(transportType: String, isReliable: Bool, supportsAsync: Bool, maxMessageSize!: Option<UInt64> = None) {
        this.transportType = transportType
        this.isReliable = isReliable
        this.supportsAsync = supportsAsync
        this.maxMessageSize = maxMessageSize
    }
}
