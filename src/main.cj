package jsonrpc

import std.collection.*
import stdx.encoding.json.*
import jsonrpc.core.*
import jsonrpc.server.*
import jsonrpc.transport.*

// Demo using JsonRpcServer
main(): Int64 {
    println("JSON-RPC Server Demo")
    println("===================")

    // Create handler
    let handler = SimpleJsonRpcHandler()

    // Register echo method
    handler.registerMethod("echo") {
        params => match (params) {
            case Some(paramsValue) => JsonRpcResult<JsonValue>.Success(paramsValue)
            case None => JsonRpcResult<JsonValue>.Success(JsonString("Hello World"))
        }
    }

    // Create transport (stdio)
    let transport = StdioTransport()

    // Create server with handler and transport
    let server = JsonRpcServer(handler, transport)

    println("Server created successfully!")

    // Test echo
    let testEcho = """
{"jsonrpc":"2.0","method":"echo","params":"Hello from client","id":"test1"}"""

    println("---> ${testEcho}")

    match (server.processMessage(testEcho)) {
        case JsonRpcResult.Success(Some(response)) => println("<--- ${response}")
        case JsonRpcResult.Success(None) => println("No response (unexpected)")
        case err => println("Error processing echo")
    }

    println("Demo completed successfully!")
    return 0
}
