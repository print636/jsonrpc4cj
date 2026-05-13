package jsonrpc.transport

import std.io.*
import std.time.*
import jsonrpc.core.*

// Standard I/O transport implementation
public class StdioTransport <: BaseTransport {
    var bufferingEnabled: Bool = false

    public init() {
        super(TransportInfo("stdio", true, false, maxMessageSize: None))
        // Stdio is always "connected"
        setConnectionStatus(ConnectionStatus.Connected)
    }

    public init(bufferingEnabled: Bool) {
        super(TransportInfo("stdio", true, false, maxMessageSize: None))
        this.bufferingEnabled = bufferingEnabled
        setConnectionStatus(ConnectionStatus.Connected)
    }

    // Connect is a no-op for stdio (always connected)
    protected func doConnect(): JsonRpcResult<Unit> {
        setConnectionStatus(ConnectionStatus.Connected)
        JsonRpcResult.Success(())
    }

    // Close is a no-op for stdio (cannot really close stdin/stdout)
    protected func doClose(): JsonRpcResult<Unit> {
        setConnectionStatus(ConnectionStatus.Disconnected)
        JsonRpcResult.Success(())
    }

    // Send data to stdout
    protected func doSend(data: String): JsonRpcResult<Unit> {
        try {
            println(data)
            if (bufferingEnabled) {
                match (flush()) {
                    case JsonRpcResult.Success(_) => JsonRpcResult.Success(())
                    case err => err
                }
            } else {
                JsonRpcResult.Success(())
            }
        } catch (e: Exception) {
            JsonRpcResult.TransportError(TransportErrorType.WriteError("Failed to write to stdout: ${e}"))
        }
    }

    // Receive data from stdin (blocking)
    protected func doReceive(): JsonRpcResult<Option<String>> {
        try {
            // In real implementation, we would use proper stdin reading
            // For now, this is a placeholder that simulates reading
            let input = Some("") // Placeholder for readLine implementation
            JsonRpcResult.Success(input)
        } catch (e: Exception) {
            JsonRpcResult.TransportError(TransportErrorType.ReadError("Failed to read from stdin: ${e}"))
        }
    }

    // Flush stdout buffer
    public func flush(): JsonRpcResult<Unit> {
        try {
            // In real implementation, this would flush stdout
            // For now, this is a placeholder
            JsonRpcResult.Success(())
        } catch (e: Exception) {
            JsonRpcResult.TransportError(TransportErrorType.WriteError("Failed to flush stdout: ${e}"))
        }
    }

    // Set buffering mode
    public func setBuffering(enabled: Bool): Unit {
        this.bufferingEnabled = enabled
    }

    // Check if buffering is enabled
    public func isBufferingEnabled(): Bool {
        bufferingEnabled
    }

    // Stdio is always connected (unless explicitly closed)
    public func isConnected(): Bool {
        connectionStatus.isConnected()
    }

    // Receive with timeout (not really applicable to stdio, but provided for interface compatibility)
    public func receiveWithTimeout(_timeout: Duration): JsonRpcResult<Option<String>> {
        // For stdio, timeout doesn't really apply, so we just do a normal receive
        // In a real implementation, this might use select() or similar
        doReceive()
    }

    // Non-blocking receive (not really applicable to stdio in most cases)
    public func receiveNonBlocking(): JsonRpcResult<Option<String>> {
        // For stdio, we don't have a good way to do non-blocking reads without platform-specific code
        // This is a limitation of the stdio transport
        JsonRpcResult.Success(None)
    }
}

// Helper class for stdio transport configuration
public struct StdioTransportConfig {
    public let bufferingEnabled: Bool
    public let autoFlush: Bool

    public init(bufferingEnabled!: Bool = false, autoFlush!: Bool = true) {
        this.bufferingEnabled = bufferingEnabled
        this.autoFlush = autoFlush
    }
}

// Factory for creating stdio transports
public class StdioTransportFactory {
    public static func create(): StdioTransport {
        StdioTransport()
    }

    public static func createWithConfig(config: StdioTransportConfig): StdioTransport {
        StdioTransport(config.bufferingEnabled)
    }

    public static func createBuffered(): StdioTransport {
        StdioTransport(true)
    }
}
