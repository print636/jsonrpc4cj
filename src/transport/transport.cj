package jsonrpc.transport

import std.collection.*
import jsonrpc.core.*

// Connection listener interface for handling connection events
public interface ConnectionListener {
    func onConnected(): Unit
    func onDisconnected(): Unit
    func onError(error: TransportErrorType): Unit
    func onDataReceived(data: String): Unit
}

// Transport layer abstraction interface
public interface Transport {
    // Send data through the transport
    func send(data: String): JsonRpcResult<Unit>

    // Receive data from the transport (non-blocking)
    func receive(): JsonRpcResult<Option<String>>

    // Close the transport connection
    func close(): JsonRpcResult<Unit>

    // Check if transport is connected
    func isConnected(): Bool

    // Get transport information
    func getTransportInfo(): TransportInfo

    // Add connection listener
    func addConnectionListener(listener: ConnectionListener): Unit

    // Remove connection listener  
    func removeConnectionListener(listener: ConnectionListener): Unit
}

// Connection manager interface
public interface ConnectionManager {
    // Establish connection
    func connect(): JsonRpcResult<Unit>

    // Close connection
    func disconnect(): JsonRpcResult<Unit>

    // Reconnect (disconnect then connect)
    func reconnect(): JsonRpcResult<Unit>

    // Get current connection status
    func getStatus(): ConnectionStatus

    // Add connection listener
    func addConnectionListener(listener: ConnectionListener): Unit

    // Remove connection listener
    func removeConnectionListener(listener: ConnectionListener): Unit
}

// Base transport implementation with common functionality
public open class BaseTransport <: Transport {
    var connectionStatus: ConnectionStatus = ConnectionStatus.Disconnected
    let listeners: ArrayList<ConnectionListener> = ArrayList<ConnectionListener>()
    let transportInfo: TransportInfo

    protected init(transportInfo: TransportInfo) {
        this.transportInfo = transportInfo
    }

    // Template method for establishing connection
    protected open func doConnect(): JsonRpcResult<Unit> {
        // Default implementation throws error - subclasses should override
        JsonRpcResult.TransportError(TransportErrorType.ConnectionError("doConnect() not implemented"))
    }

    // Template method for closing connection
    protected open func doClose(): JsonRpcResult<Unit> {
        // Default implementation throws error - subclasses should override  
        JsonRpcResult.TransportError(TransportErrorType.ConnectionError("doClose() not implemented"))
    }

    // Template method for sending data
    protected open func doSend(_data: String): JsonRpcResult<Unit> {
        // Default implementation throws error - subclasses should override
        JsonRpcResult.TransportError(TransportErrorType.WriteError("doSend() not implemented"))
    }

    // Template method for receiving data
    protected open func doReceive(): JsonRpcResult<Option<String>> {
        // Default implementation throws error - subclasses should override
        JsonRpcResult.TransportError(TransportErrorType.ReadError("doReceive() not implemented"))
    }

    // Implementation of Transport interface
    public func send(data: String): JsonRpcResult<Unit> {
        if (!isConnected()) {
            return JsonRpcResult.TransportError(TransportErrorType.ConnectionError("Not connected"))
        }

        match (doSend(data)) {
            case JsonRpcResult.Success(result) =>
                notifyDataSent(data)
                JsonRpcResult.Success(result)
            case err => err
        }
    }

    public func receive(): JsonRpcResult<Option<String>> {
        if (!isConnected()) {
            return JsonRpcResult.TransportError(TransportErrorType.ConnectionError("Not connected"))
        }

        match (doReceive()) {
            case JsonRpcResult.Success(Some(data)) =>
                notifyDataReceived(data)
                JsonRpcResult.Success(Some(data))
            case result => result
        }
    }

    public func close(): JsonRpcResult<Unit> {
        match (doClose()) {
            case JsonRpcResult.Success(result) =>
                setConnectionStatus(ConnectionStatus.Disconnected)
                JsonRpcResult.Success(result)
            case err => err
        }
    }

    public open func isConnected(): Bool {
        connectionStatus.isConnected()
    }

    public func getTransportInfo(): TransportInfo {
        transportInfo
    }

    public func addConnectionListener(listener: ConnectionListener): Unit {
        listeners.add(listener)
    }

    public func removeConnectionListener(_listener: ConnectionListener): Unit {
        // Remove listener (simplified implementation)
        // Note: In Cangjie, we need to use a different approach for object comparison
        listeners.clear() // For now, simplified by clearing all listeners
        // TODO: Implement proper listener removal when object equality is available
    }

    // Protected methods for subclasses
    protected func setConnectionStatus(status: ConnectionStatus): Unit {
        let oldStatus = this.connectionStatus
        this.connectionStatus = status

        // Notify listeners of status changes
        match (status) {
            case ConnectionStatus.Connected =>
                if (!oldStatus.isConnected()) {
                    notifyConnected()
                }
            case ConnectionStatus.Disconnected =>
                if (oldStatus.isConnected()) {
                    notifyDisconnected()
                }
            case ConnectionStatus.Error(msg) => notifyError(TransportErrorType.ConnectionError(msg))
            case _ => ()
        }
    }

    protected func notifyConnected(): Unit {
        for (listener in listeners) {
            try {
                listener.onConnected()
            } catch (e: Exception) {
                // Log error but don't fail
                println("Error in connection listener: ${e}")
            }
        }
    }

    protected func notifyDisconnected(): Unit {
        for (listener in listeners) {
            try {
                listener.onDisconnected()
            } catch (e: Exception) {
                // Log error but don't fail
                println("Error in connection listener: ${e}")
            }
        }
    }

    protected func notifyError(error: TransportErrorType): Unit {
        for (listener in listeners) {
            try {
                listener.onError(error)
            } catch (e: Exception) {
                // Log error but don't fail
                println("Error in connection listener: ${e}")
            }
        }
    }

    protected func notifyDataReceived(data: String): Unit {
        for (listener in listeners) {
            try {
                listener.onDataReceived(data)
            } catch (e: Exception) {
                // Log error but don't fail
                println("Error in connection listener: ${e}")
            }
        }
    }

    protected func notifyDataSent(_data: String): Unit {
        // Hook for subclasses to override if needed
    }
}
