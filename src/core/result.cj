package jsonrpc.core

import stdx.encoding.json.*

// Transport error types
public enum TransportErrorType <: ToString {
    | ConnectionError(String)
    | ReadError(String)
    | WriteError(String)
    | TimeoutError(String)
    | ProtocolError(String)

    public func toString(): String {
        match (this) {
            case ConnectionError(msg) => "Connection error: ${msg}"
            case ReadError(msg) => "Read error: ${msg}"
            case WriteError(msg) => "Write error: ${msg}"
            case TimeoutError(msg) => "Timeout error: ${msg}"
            case ProtocolError(msg) => "Protocol error: ${msg}"
        }
    }
}

// Unified result type for error handling
public enum JsonRpcResult<T> {
    | Success(T)
    | ProtocolError(JsonRpcError)
    | TransportError(TransportErrorType)
    | ParseError(String)
    | ValidationError(String)

    // Check if result is successful
    public func isSuccess(): Bool {
        match (this) {
            case Success(_) => true
            case _ => false
        }
    }

    // Check if result is an error
    public func isError(): Bool {
        !isSuccess()
    }

    // Unwrap the value (may throw exception)
    public func unwrap(): T {
        match (this) {
            case Success(value) => value
            case ProtocolError(err) => throw JsonRpcException(err)
            case TransportError(err) => throw TransportException(err)
            case ParseError(msg) => throw Exception("Parse error: ${msg}")
            case ValidationError(msg) => throw Exception("Validation error: ${msg}")
        }
    }

    // Unwrap the value or return default
    public func unwrapOr(default: T): T {
        match (this) {
            case Success(value) => value
            case _ => default
        }
    }

    // Map function for transforming the success value
    public func map<U>(f: (T) -> U): JsonRpcResult<U> {
        match (this) {
            case Success(value) => JsonRpcResult<U>.Success(f(value))
            case ProtocolError(err) => JsonRpcResult<U>.ProtocolError(err)
            case TransportError(err) => JsonRpcResult<U>.TransportError(err)
            case ParseError(msg) => JsonRpcResult<U>.ParseError(msg)
            case ValidationError(msg) => JsonRpcResult<U>.ValidationError(msg)
        }
    }

    // Flat map function for chaining operations
    public func flatMap<U>(f: (T) -> JsonRpcResult<U>): JsonRpcResult<U> {
        match (this) {
            case Success(value) => f(value)
            case ProtocolError(err) => JsonRpcResult<U>.ProtocolError(err)
            case TransportError(err) => JsonRpcResult<U>.TransportError(err)
            case ParseError(msg) => JsonRpcResult<U>.ParseError(msg)
            case ValidationError(msg) => JsonRpcResult<U>.ValidationError(msg)
        }
    }

    // Get error message if available
    public func getErrorMessage(): Option<String> {
        match (this) {
            case Success(_) => None
            case ProtocolError(err) => Some(err.getMessage())
            case TransportError(err) => Some(err.toString())
            case ParseError(msg) => Some(msg)
            case ValidationError(msg) => Some(msg)
        }
    }
}
