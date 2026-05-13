package jsonrpc.server

import std.collection.*
import stdx.encoding.json.*
import jsonrpc.core.*

// Request handler interface for processing JSON-RPC requests
public interface JsonRpcHandler {
    // Handle a JSON-RPC request and return a response
    func handleRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcResponse>

    // Handle a JSON-RPC notification (no response expected)
    func handleNotification(notification: JsonRpcNotification): JsonRpcResult<Unit>

    // Get list of supported methods
    func getSupportedMethods(): ArrayList<String>

    // Check if a method is supported
    func supportsMethod(method: String): Bool

    // Check if a notification method is supported
    func supportsNotification(method: String): Bool
}

// Method handler function type for requests
public type RequestHandler = (Option<JsonValue>) -> JsonRpcResult<JsonValue>

// Method handler function type for notifications
public type NotificationHandler = (Option<JsonValue>) -> JsonRpcResult<Unit>

// Simple HashMap-based JSON-RPC handler implementation
public class SimpleJsonRpcHandler <: JsonRpcHandler {
    let methodHandlers: HashMap<String, RequestHandler> = HashMap<String, RequestHandler>()
    let notificationHandlers: HashMap<String, NotificationHandler> = HashMap<String, NotificationHandler>()

    public init() {}

    // Register a method handler for requests
    public func registerMethod(method: String, handler: RequestHandler): Unit {
        if (JsonRpcProtocol.isReservedMethod(method)) {
            println("Warning: Registering handler for reserved method: ${method}")
        }
        methodHandlers[method] = handler
    }

    // Register a method handler for notifications
    public func registerNotification(method: String, handler: NotificationHandler): Unit {
        if (JsonRpcProtocol.isReservedMethod(method)) {
            println("Warning: Registering handler for reserved notification method: ${method}")
        }
        notificationHandlers[method] = handler
    }

    // Unregister a method handler
    public func unregisterMethod(method: String): Bool {
        match (methodHandlers.remove(method)) {
            case Some(_) => true
            case None => false
        }
    }

    // Unregister a notification handler
    public func unregisterNotification(method: String): Bool {
        match (notificationHandlers.remove(method)) {
            case Some(_) => true
            case None => false
        }
    }

    // Handle JSON-RPC request
    public func handleRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcResponse> {
        match (methodHandlers.get(request.method)) {
            case Some(handler) => match (handler(request.params)) {
                case JsonRpcResult.Success(result) => JsonRpcResult.Success(JsonRpcResponse.success(request.id, result))
                case JsonRpcResult.ValidationError(msg) => JsonRpcResult.Success(
                    JsonRpcResponse.errorResponse(request.id, JsonRpcError.invalidParams(message: msg)))
                case JsonRpcResult.ProtocolError(err) => JsonRpcResult.Success(
                    JsonRpcResponse.errorResponse(request.id, err))
                case JsonRpcResult.ParseError(msg) => JsonRpcResult.Success(
                    JsonRpcResponse.errorResponse(request.id, JsonRpcError.internalError(message: "Parse error: ${msg}")))
                case JsonRpcResult.TransportError(err) => JsonRpcResult.Success(
                    JsonRpcResponse.errorResponse(request.id,
                        JsonRpcError.internalError(message: "Transport error: ${err}")))
            }
            case None => JsonRpcResult.Success(
                JsonRpcResponse.errorResponse(request.id, JsonRpcError.methodNotFound(request.method)))
        }
    }

    // Handle JSON-RPC notification
    public func handleNotification(notification: JsonRpcNotification): JsonRpcResult<Unit> {
        match (notificationHandlers.get(notification.method)) {
            case Some(handler) => match (handler(notification.params)) {
                case JsonRpcResult.Success(result) => JsonRpcResult.Success(result)
                case err =>
                    // For notifications, we log errors but don't send responses
                    let errorMsg = match (err.getErrorMessage()) {
                        case Some(msg) => msg
                        case None => "Unknown error"
                    }
                    println("Error handling notification '${notification.method}': ${errorMsg}")
                    JsonRpcResult.Success(())
            }
            case None =>
                // Method not found for notification - just ignore silently per JSON-RPC spec
                JsonRpcResult.Success(())
        }
    }

    // Get supported methods
    public func getSupportedMethods(): ArrayList<String> {
        var methods = ArrayList<String>()
        for ((method, _) in methodHandlers) {
            methods.add(method)
        }
        for ((method, _) in notificationHandlers) {
            if (!methods.contains(method)) { // Avoid duplicates
                methods.add(method)
            }
        }
        return methods
    }

    // Check if method is supported for requests
    public func supportsMethod(method: String): Bool {
        methodHandlers.contains(method)
    }

    // Check if method is supported for notifications
    public func supportsNotification(method: String): Bool {
        notificationHandlers.contains(method)
    }

    // Check if any handler exists for method
    public func hasMethod(method: String): Bool {
        supportsMethod(method) || supportsNotification(method)
    }

    // Get handler statistics
    public func getHandlerStats(): HandlerStats {
        HandlerStats(
            UInt32(methodHandlers.size),
            UInt32(notificationHandlers.size)
        )
    }
}

// Handler statistics
public struct HandlerStats {
    public let requestHandlerCount: UInt32
    public let notificationHandlerCount: UInt32

    public init(requestHandlerCount: UInt32, notificationHandlerCount: UInt32) {
        this.requestHandlerCount = requestHandlerCount
        this.notificationHandlerCount = notificationHandlerCount
    }

    public func getTotalHandlerCount(): UInt32 {
        requestHandlerCount + notificationHandlerCount
    }
}

// Composite handler that can combine multiple handlers
public class CompositeJsonRpcHandler <: JsonRpcHandler {
    let handlers: ArrayList<JsonRpcHandler> = ArrayList<JsonRpcHandler>()

    public init() {}

    // Add a handler to the composite
    public func addHandler(handler: JsonRpcHandler): Unit {
        handlers.add(handler)
    }

    // Remove a handler from the composite
    public func removeHandler(handler: JsonRpcHandler): Bool {
        // Simplified removal - clear all handlers for now
        // TODO: Implement proper handler removal when object equality is available
        let hadHandlers = handlers.size > 0
        handlers.clear()
        return hadHandlers
    }

    // Handle request by trying each handler in order
    public func handleRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcResponse> {
        for (handler in handlers) {
            if (handler.supportsMethod(request.method)) {
                return handler.handleRequest(request)
            }
        }
        // No handler found
        JsonRpcResult.Success(JsonRpcResponse.errorResponse(request.id, JsonRpcError.methodNotFound(request.method)))
    }

    // Handle notification by trying each handler in order
    public func handleNotification(notification: JsonRpcNotification): JsonRpcResult<Unit> {
        for (handler in handlers) {
            if (handler.supportsNotification(notification.method)) {
                return handler.handleNotification(notification)
            }
        }
        // No handler found - silently ignore per JSON-RPC spec
        JsonRpcResult.Success(())
    }

    // Get supported methods from all handlers
    public func getSupportedMethods(): ArrayList<String> {
        var allMethods = ArrayList<String>()
        for (handler in handlers) {
            let methods = handler.getSupportedMethods()
            for (method in methods) {
                if (!allMethods.contains(method)) {
                    allMethods.add(method)
                }
            }
        }
        return allMethods
    }

    // Check if any handler supports the method
    public func supportsMethod(method: String): Bool {
        for (handler in handlers) {
            if (handler.supportsMethod(method)) {
                return true
            }
        }
        return false
    }

    // Check if any handler supports the notification
    public func supportsNotification(method: String): Bool {
        for (handler in handlers) {
            if (handler.supportsNotification(method)) {
                return true
            }
        }
        return false
    }
}
