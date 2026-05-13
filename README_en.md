# JSON-RPC 2.0 Library for Cangjie

A complete, type-safe JSON-RPC 2.0 protocol library implementation written in the Cangjie programming language, supporting requests, responses, notifications, and batch operations.

## Project Overview

This is a JSON-RPC 2.0 library implementation written in the Cangjie programming language. It provides a complete, type-safe JSON-RPC protocol implementation supporting requests, responses, notifications, and batch operations.

### Key Features

- ✅ **Complete JSON-RPC 2.0 Protocol Support** - Strict adherence to JSON-RPC 2.0 specification
- ✅ **Type Safety** - Uses Cangjie's type system to ensure runtime safety
- ✅ **Modular Architecture** - Clearly separated core components and interfaces
- ✅ **Batch Processing Support** - Complete batch request and response handling
- ✅ **Extensibility** - Interface-based design allows custom handler implementations
- ✅ **Complete Test Coverage** - 59 unit tests + 23 performance benchmark tests
- ✅ **High Performance** - Optimized serialization and parsing performance

## Quick Start

### Installation and Building

```bash
# Build the project
cjpm build

# Run tests
cjpm test

# Run performance benchmarks
cjpm bench

# Clean build artifacts
cjpm clean
```

### Basic Usage Examples

#### 1. Creating a Server

```cangjie
import jsonrpc.server.*
import jsonrpc.core.*
import stdx.encoding.json.*

// Create handler
let handler = SimpleJsonRpcHandler()

// Register method handler
let echoHandler: RequestHandler = { params =>
    match (params) {
        case Some(value) => JsonRpcResult.Success(value)
        case None => JsonRpcResult.Success(JsonString("empty"))
    }
}
handler.registerMethod("echo", echoHandler)

// Create server
let server = JsonRpcServer(handler)

// Start server
match (server.start()) {
    case JsonRpcResult.Success(_) => println("Server started")
    case JsonRpcResult.Error(err) => println("Start failed: ${err}")
}
```

#### 2. Processing Requests

```cangjie
// Process JSON-RPC request
let requestJson = '{"jsonrpc":"2.0","method":"echo","params":"hello","id":"1"}'
match (server.processMessage(requestJson)) {
    case JsonRpcResult.Success(Some(response)) => println("Response: ${response}")
    case JsonRpcResult.Success(None) => println("Processing notification")
    case JsonRpcResult.Error(err) => println("Processing error: ${err}")
}
```

#### 3. Batch Requests

```cangjie
// Process batch requests
let batchJson = '[
    {"jsonrpc":"2.0","method":"echo","params":"hello","id":"1"},
    {"jsonrpc":"2.0","method":"echo","params":"world","id":"2"}
]'
match (server.processBatchMessage(batchJson)) {
    case JsonRpcResult.Success(responses) => println("Batch response: ${responses}")
    case JsonRpcResult.Error(err) => println("Batch error: ${err}")
}
```

## Architecture Design

### Core Components

The project follows a modular architecture with complete test coverage:

#### `src/core/` - Core Message Types and Tests

**Implementation**: `src/core/message.cj`
Contains fundamental JSON-RPC 2.0 message structures:
- `RequestId` enum - handles string, number, or null type IDs
- `JsonRpcRequest` struct - request messages with method, params, and id
- `JsonRpcResponse` struct - response messages with result or error
- `JsonRpcNotification` struct - notification messages (no ID)
- `JsonRpcError` struct - standardized error objects

**Tests**: `src/core/message_test.cj` (18 test cases)
Comprehensive unit tests covering all core message functionality.

#### `src/codec/` - Message Parsing and Validation

**Implementation**: `src/codec/parser.cj`
Central parsing logic:
- `JsonRpcParser` class - main parser with strict JSON-RPC 2.0 compliance
- `JsonRpcMessage` enum - discriminated union of all message types
- `ParseResult` enum - type-safe parsing results
- Static factory methods for standard error responses (-32700 to -32603)

**Tests**: `src/codec/parser_test.cj` (20 test cases)
Extensive parsing, validation, and error handling tests.

#### `src/server/` - Server Implementation

**Implementation**: `src/server/server.cj`
Server infrastructure:
- `JsonRpcHandler` interface - defines request/notification processing
- `SimpleJsonRpcHandler` class - HashMap-based method routing
- `JsonRpcServer` class - main server supporting single and batch message processing
- Support for method registration via function references
- Comprehensive error handling and response generation

**Tests**: `src/server/server_test.cj` (21 test cases)
Complete server functionality, handler registration, and message processing tests.

#### `src/benchmark/` - Performance Testing

**Implementation**: `src/benchmark/benchmark.cj`
Comprehensive performance test suite using Cangjie `@Bench` macros covering:
- Message serialization performance across all types
- Parsing performance for various JSON-RPC message formats
- Server throughput and processing capabilities
- Handler registration and lookup performance
- Error handling and recovery performance

### Design Patterns

1. **Type Safety**: Extensive use of Option types and pattern matching to eliminate null pointer errors
2. **Protocol Compliance**: Strict adherence to JSON-RPC 2.0 specification with proper validation
3. **Error Handling**: Complete error taxonomy with standard error codes and custom error support
4. **Extensibility**: Interface-based design allows custom handler implementations
5. **Batch Processing**: Full support for batch requests as specified in JSON-RPC 2.0

## Testing

### Test Coverage

The project has a complete test suite including unit tests and performance benchmarks:

#### Unit Tests (59 test cases)

**Core Message Type Tests** - `src/core/message_test.cj` (18 test cases):
- RequestIdTests (6 test cases) - String, number, null ID creation and serialization
- JsonRpcRequestTests (4 test cases) - Request message creation, parameter handling, validation
- JsonRpcResponseTests (3 test cases) - Success and error response handling
- JsonRpcNotificationTests (3 test cases) - Notification message handling
- JsonRpcMessageTests (2 test cases) - Message type enum and serialization

**Codec Tests** - `src/codec/parser_test.cj` (20 test cases):
- ParserConfigTests (2 test cases) - Parser configuration
- JsonRpcParserTests (10 test cases) - Various message type parsing and error handling
- JsonRpcParserFactoryTests (5 test cases) - Standard error response creation
- JsonRpcParserValidationTests (3 test cases) - Message validation logic

**Server Implementation Tests** - `src/server/server_test.cj` (21 test cases):
- ServerConfigTests (2 test cases) - Server configuration
- ServerStatsTests (2 test cases) - Statistics information
- SimpleJsonRpcHandlerTests (5 test cases) - Handler registration and invocation
- JsonRpcServerTests (9 test cases) - Complete server functionality
- CompositeJsonRpcHandlerTests (3 test cases) - Composite handler functionality

#### Performance Benchmark Tests (23 benchmark tests)

**Message Serialization Benchmarks**:
- Request serialization performance (basic and with parameters)
- Response and error response serialization performance
- Notification serialization performance

**Message Parsing Benchmarks**:
- Parsing performance for various JSON-RPC message types
- Batch request parsing performance

**Server Performance Benchmarks**:
- Simple and calculation request processing performance
- Notification and invalid request processing performance
- Batch request processing performance

**Handler Benchmarks**:
- Method registration and lookup performance
- Unknown method lookup performance
- Supported method list retrieval performance

**Error Handling Benchmarks**:
- Standard and custom error creation performance
- Error serialization and response creation performance

### Running Tests

```bash
# Run all unit tests
cjpm test

# Run performance benchmarks
cjpm bench

# View detailed test reports
cjpm test --verbose

# Generate HTML performance reports
cjpm bench --report-format=html

# Export performance data as CSV
cjpm bench --report-format=csv-raw
```

### Test Results

- **Unit Tests**: 59/59 passed ✅
- **Performance Tests**: 23/23 passed ✅
- **Build Status**: Success ✅
- **Protocol Compliance**: JSON-RPC 2.0 fully compatible ✅

## API Reference

For complete API documentation, see [docs/api-reference.md](docs/api-reference.md)

### Core Message Types

- `RequestId` - JSON-RPC request identifier (string, number, or null)
- `JsonRpcRequest` - JSON-RPC request message
- `JsonRpcResponse` - JSON-RPC response message
- `JsonRpcNotification` - JSON-RPC notification message (no ID)
- `JsonRpcError` - Standardized error object

### Server Components

- `JsonRpcHandler` - Handler interface
- `SimpleJsonRpcHandler` - Simple handler implementation
- `JsonRpcServer` - Main server class
- `CompositeJsonRpcHandler` - Composite handler

### Parsing and Serialization

- `JsonRpcParser` - Message parser
- `JsonRpcMessage` - Message type enum
- `ParseResult` - Parse result enum

## Dependencies

- **Core Dependency**: `stdx.encoding.json` for JSON processing
- **Collections**: `std.collection.HashMap` and `ArrayList` for data structures
- **Extended Library**: Uses Cangjie Extended Standard Library located at `third_party/stdx/`

The extended library provides pre-compiled binaries and headers for:
- JSON encoding/decoding (`stdx.encoding.json`)
- HTTP networking (`stdx.net.http`)
- Cryptographic functions (`stdx.crypto`)
- Enhanced testing capabilities (`stdx.unittest`)

## Language Features

### Used Cangjie Language Features

1. **Pattern Matching**: Extensive use of `match` statements for type discrimination
2. **Option Types**: Safe null handling with `Option<T>` and `Some/None` patterns
3. **Enums with Data**: Rich enum types like `RequestId` and `JsonRpcMessage`
4. **Interfaces and Classes**: Clean separation of concerns with `JsonRpcHandler` interface
5. **Exception Handling**: `try/catch` blocks with proper error propagation
6. **Function Types**: First-class functions for method handlers `(Option<JsonValue>) -> JsonValue`

### Error Handling Strategy

The library implements a multi-layered error handling approach:
- **Parse Level**: `ParseResult` enum captures JSON and protocol errors
- **Protocol Level**: Standard JSON-RPC error codes with proper error objects
- **Application Level**: Exception handling in method handlers with error response generation
- **Batch Level**: Individual message error isolation within batch processing

## Development Workflow

When working on this codebase:

1. **Adding New Methods**: Register handlers via `SimpleJsonRpcHandler.registerMethod()`
2. **Custom Handlers**: Implement `JsonRpcHandler` interface for complex routing
3. **Testing Changes**: Always run `cjpm test` to ensure all 59 test cases pass
4. **Performance Impact**: Use `cjpm bench` to verify no performance regressions
5. **Protocol Compliance**: Ensure all changes maintain JSON-RPC 2.0 specification compliance

### Code Quality Standards

- All new functionality must include corresponding unit tests
- Performance-critical code should include benchmark tests
- Use Cangjie idioms: pattern matching, Option types, proper error handling
- Follow established naming conventions and code organization
- Maintain comprehensive documentation for public APIs

## License

This project is open-sourced under the MIT License.

## Contributing

Contributions are welcome! Please ensure:
1. All tests pass
2. Follow code style guidelines
3. Add tests for new features
4. Update relevant documentation

---

This library is designed for use as a dependency in larger Cangjie language servers or RPC-based applications.