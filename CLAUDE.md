# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a JSON-RPC 2.0 library implementation written in the Cangjie programming language. It provides a complete, type-safe JSON-RPC protocol implementation supporting requests, responses, notifications, and batch operations.

## Build System and Commands

This project uses CJPM (Cangjie Package Manager) as its build system, configured in `cjpm.toml`:

### Cangjie Language Resources
The `@～/code/cangjie_corpus/` directory contains comprehensive Cangjie language documentation, extended libraries, and examples:

#### CangjieCorpus/ - Official Documentation Hub
Complete Cangjie language documentation synchronized with v1.0.0:

- `extra/` - Extended documentation for core data types:
  - Array, ArrayList, HashMap, HashSet, String, Option types
  - Functional programming concepts and utilities
  - Collection operations and algorithms

- `libs/std/` - Complete standard library documentation (30+ packages):
  - Core: collection, io, math, time, random, sort
  - System: fs, process, env, posix, runtime
  - Network & Security: net, crypto, database_sql
  - Development: unittest, reflect, deriving, ast
  - Concurrency: sync, collection_concurrent

- `manual/source_zh_cn/` - Comprehensive Chinese language manual:
  - Basic programming concepts and data types
  - Object-oriented programming (classes, interfaces, inheritance)
  - Functional programming (functions, lambdas, closures) 
  - Advanced features (generics, macros, FFI, reflection)
  - Concurrency and threading patterns
  - Error handling and pattern matching
  - Package management and project structure

- `tools/source_zh_cn/` - Complete toolchain documentation:
  - IDE integration and language services
  - Command-line tools (cjpm, cjfmt, cjlint, cjdb, cjprof)
  - Build system and compilation options

#### cangjie_stdx/ - Extended Standard Library
Additional functionality beyond core standard library with source code:

- `src/stdx/` - Implementation code for extended modules:
  - aspectCJ: Aspect-oriented programming support
  - compress: Compression and decompression utilities  
  - crypto: Advanced cryptographic capabilities
  - encoding: JSON, Base64, hex, and URL encoding
  - log/logger: Comprehensive logging frameworks
  - net: Extended networking including HTTP and TLS
  - serialization: Object serialization/deserialization
  - unittest: Enhanced testing capabilities

- `doc/libs_stdx/` - Documentation for extended library modules
- Build system with CMake integration and cross-platform support

#### canjie_examples/ - Rich Example Collection  
Diverse working projects demonstrating real-world usage:

- **Applications**: AIChat (LLM integration), HTTP (client/server), MySQL (database), TCP chat systems
- **Algorithms**: BTree implementations, Cube (3D matrices), Combinator (parser library)
- **Language Features**: Macro examples (CurryMacro, DebounceThrottleMacro), FFI examples, concurrency patterns
- **Comprehensive Feature Demos**: Complete examples in `Features/` covering functional programming, generics, extensions, threading

Each example includes complete cjpm.toml configurations and represents production-ready code patterns.

### Essential Development Commands

- **Build the project**: `cjpm build`
- **Run tests**: `cjpm test` (59 test cases)
- **Run benchmarks**: `cjpm bench` (Performance benchmarks)
- **Run the executable**: `cjpm run`
- **Clean build artifacts**: `cjpm clean`

### Package Configuration

The project is configured as:
- Name: `jsonrpc`
- Version: `1.0.0`
- Output type: `static` (static library)
- CJC version: `1.0.0`
- Uses extended standard library (`stdx`) for JSON processing

## Architecture and Code Structure

### Core Components

The library follows a modular architecture with comprehensive test coverage:

#### `src/core/` - Core Message Types and Tests

**Implementation**: `src/core/message.cj`
Contains the fundamental JSON-RPC 2.0 message structures:
- `RequestId` enum - handles string, number, or null IDs
- `JsonRpcRequest` struct - request messages with method, params, and id
- `JsonRpcResponse` struct - response messages with result or error
- `JsonRpcNotification` struct - notification messages (no id)
- `JsonRpcError` struct - standardized error objects

**Tests**: `src/core/message_test.cj` (18 test cases)
Comprehensive unit tests covering all core message functionality.

All message types provide:
- `toJsonValue()` and `toString()` for serialization
- `from(JsonValue)` static methods for deserialization
- Type-safe construction and validation

#### `src/codec/` - Message Parsing and Validation

**Implementation**: `src/codec/parser.cj`
Central parsing logic with:
- `JsonRpcParser` class - main parser with strict JSON-RPC 2.0 compliance
- `JsonRpcMessage` enum - discriminated union of all message types
- `ParseResult` enum - type-safe parsing results (Success/ParseError/InvalidMessage)
- Static factory methods for standard error responses (-32700 to -32603)

**Tests**: `src/codec/parser_test.cj` (20 test cases)
Extensive testing of parsing, validation, and error handling.

#### `src/server/` - Server Implementation

**Implementation**: `src/server/server.cj`
Server infrastructure providing:
- `JsonRpcHandler` interface - defines request/notification processing
- `SimpleJsonRpcHandler` class - HashMap-based method routing
- `JsonRpcServer` class - main server with single and batch message processing
- Support for method registration via function references
- Comprehensive error handling and response generation

**Tests**: `src/server/server_test.cj` (21 test cases)
Complete testing of server functionality, handler registration, and message processing.

#### `src/benchmark/` - Performance Testing

**Implementation**: `src/benchmark/benchmark.cj`
Comprehensive performance test suite using Cangjie `@Bench` macros covering:
- Message serialization performance across all types
- Parsing performance for various JSON-RPC message formats
- Server throughput and processing capabilities
- Handler registration and lookup performance
- Error handling and recovery performance

### Key Design Patterns

1. **Type Safety**: Extensive use of Option types and pattern matching to eliminate null pointer errors
2. **Protocol Compliance**: Strict adherence to JSON-RPC 2.0 specification with proper validation
3. **Error Handling**: Complete error taxonomy with standard error codes and custom error support
4. **Extensibility**: Interface-based design allows custom handler implementations
5. **Batch Processing**: Full support for batch requests as specified in JSON-RPC 2.0

### Testing Architecture

完整的测试套件包含单元测试和性能基准测试，覆盖所有核心功能：

#### Unit Tests (59个测试用例)

**Core Message Tests** - `src/core/message_test.cj`:
- `RequestIdTests` (6 test cases) - 测试RequestId枚举的字符串、数字、null ID类型
- `JsonRpcRequestTests` (4 test cases) - 测试JSON-RPC请求消息的创建和序列化
- `JsonRpcResponseTests` (3 test cases) - 测试成功和错误响应消息
- `JsonRpcNotificationTests` (3 test cases) - 测试通知消息
- `JsonRpcMessageTests` (2 test cases) - 测试消息类型枚举

**Codec Parsing Tests** - `src/codec/parser_test.cj`:
- `ParserConfigTests` (2 test cases) - 测试解析器配置
- `JsonRpcParserTests` (10 test cases) - 测试各种消息类型的解析和验证
- `JsonRpcParserFactoryTests` (5 test cases) - 测试标准错误响应的工厂方法
- `JsonRpcParserValidationTests` (3 test cases) - 测试消息验证逻辑

**Server Implementation Tests** - `src/server/server_test.cj`:
- `ServerConfigTests` (2 test cases) - 测试服务器配置
- `ServerStatsTests` (2 test cases) - 测试服务器统计信息
- `SimpleJsonRpcHandlerTests` (5 test cases) - 测试方法和通知处理器的注册与调用
- `JsonRpcServerTests` (9 test cases) - 测试服务器完整功能（启动、停止、消息处理、批量处理）
- `CompositeJsonRpcHandlerTests` (3 test cases) - 测试复合处理器功能

#### Performance Benchmarks - `src/benchmark/benchmark.cj`:

使用Cangjie `@Bench` 宏实现的性能测试套件：

- **MessageSerializationBenchmarks** - 消息序列化性能（请求、响应、错误、通知）
- **MessageParsingBenchmarks** - 消息解析性能（各种JSON-RPC消息类型和批量消息）
- **ServerPerformanceBenchmarks** - 服务器处理性能（简单请求、计算、通知、无效请求、批量处理）
- **HandlerBenchmarks** - 处理器性能（方法注册、查找、批量方法管理）
- **ErrorHandlingBenchmarks** - 错误处理性能（标准错误、自定义错误、错误序列化）

所有测试用例使用Cangjie `unittest` 框架，包含完整的断言验证、生命周期管理和错误处理测试。

## Dependencies and Third-Party Integration

- **Core Dependency**: `stdx.encoding.json` for JSON processing
- **Collections**: `std.collection.HashMap` and `ArrayList` for data structures
- **Extended Library**: Uses Cangjie Extended Standard Library (stdx) located in `third_party/stdx/`

The extended library provides pre-compiled binaries and headers for:
- JSON encoding/decoding (`stdx.encoding.json`)
- HTTP networking (`stdx.net.http`)
- Cryptographic functions (`stdx.crypto`)
- Enhanced testing capabilities (`stdx.unittest`)

## Language-Specific Patterns

### Cangjie Language Features Used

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

The library is designed for use as a dependency in larger Cangjie language server or RPC-based applications.