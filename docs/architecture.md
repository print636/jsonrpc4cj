# JSON-RPC 2.0 库架构设计

本文档描述了仓颉JSON-RPC 2.0库的架构设计，旨在提供更好的模块化、可扩展性和性能。

## 架构概览

### 系统架构图

```
┌─────────────────────────────────────────┐
│              应用接口层                  │  <- 用户接口层
│  - JsonRpcServer                        │
│  - JsonRpcClient                        │
│  - 工具类和辅助函数                      │
├─────────────────────────────────────────┤
│            协议实现层                   │  <- 协议层
│  - 消息类型定义                         │
│  - 错误处理系统                         │  
│  - 验证逻辑                             │
├─────────────────────────────────────────┤
│           传输抽象层                    │  <- 传输层
│  - 传输接口抽象                         │
│  - 连接管理                             │
│  - I/O操作                              │
├─────────────────────────────────────────┤
│            编解码层                     │  <- 编解码层
│  - JSON解析                             │
│  - 消息序列化                           │
│  - 消息验证                             │
└─────────────────────────────────────────┘
```

## 核心设计原则

### 1. 分层架构

采用清晰的分层架构，每层职责明确：
- **应用接口层**: 提供高级API，隐藏底层复杂性
- **协议实现层**: 实现JSON-RPC 2.0协议规范
- **传输抽象层**: 抽象不同的传输方式
- **编解码层**: 处理数据的序列化和反序列化

### 2. 接口导向设计

使用接口定义核心抽象，支持依赖注入和可扩展性：
- 所有主要组件都基于接口设计
- 支持运行时替换实现
- 便于单元测试和模拟

### 3. 统一错误处理

采用Result<T, E>模式和统一的错误类型系统：
- 类型安全的错误处理
- 明确的错误传播路径
- 标准化的错误信息

### 4. 高性能设计

针对性能关键路径进行优化：
- 最小化内存分配
- 优化序列化和解析性能
- 支持批处理操作

## 模块结构

### 目录组织

```
src/
├── core/                    # 核心协议实现
│   ├── message.cj          # 消息类型定义
│   ├── error.cj            # 错误处理系统
│   ├── protocol.cj         # 协议规范实现
│   ├── result.cj           # 结果类型定义
│   └── message_test.cj     # 核心消息测试
├── codec/                   # 编解码模块
│   ├── parser.cj           # JSON解析器
│   ├── serializer.cj       # 序列化器
│   └── parser_test.cj      # 解析器测试
├── transport/              # 传输层抽象
│   ├── transport.cj        # 传输接口定义
│   └── stdio.cj            # 标准输入输出传输
├── server/                 # 服务端实现
│   ├── server.cj           # 服务器核心
│   ├── handler.cj          # 请求处理器
│   ├── middleware.cj       # 中间件支持
│   └── server_test.cj      # 服务器测试
├── utils/                  # 工具类
│   └── utilities.cj        # 通用工具函数
├── benchmark/              # 性能测试
│   └── benchmark.cj        # 基准测试
└── main.cj                # 入口文件
```

## 核心组件设计

### 1. 统一结果类型

```cangjie
// 统一的结果类型，用于错误处理
public enum JsonRpcResult<T> {
    | Success(T)
    | ProtocolError(JsonRpcError)
    | TransportError(TransportError) 
    | ParseError(String)
    | ValidationError(String)
    
    public func isSuccess(): Bool
    public func isError(): Bool
    public func map<U>(f: (T) -> U): JsonRpcResult<U>
    public func flatMap<U>(f: (T) -> JsonRpcResult<U>): JsonRpcResult<U>
}
```

### 2. 增强的错误系统

```cangjie
public enum JsonRpcError {
    // 标准JSON-RPC错误
    | ParseError(String)           // -32700
    | InvalidRequest(String)       // -32600
    | MethodNotFound(String)       // -32601
    | InvalidParams(String)        // -32602
    | InternalError(String)        // -32603
    
    // 自定义错误
    | CustomError(Int64, String, Option<JsonValue>)
    
    public func getCode(): Int64
    public func getMessage(): String
    public func getData(): Option<JsonValue>
}
```

### 3. 传输层抽象

```cangjie
// 传输接口
public interface Transport {
    func send(data: String): JsonRpcResult<Unit>
    func receive(): JsonRpcResult<Option<String>>
    func close(): JsonRpcResult<Unit>
    func isConnected(): Bool
    func getTransportInfo(): TransportInfo
}

// 连接生命周期管理
public interface ConnectionManager {
    func connect(): JsonRpcResult<Unit>
    func disconnect(): JsonRpcResult<Unit>
    func reconnect(): JsonRpcResult<Unit>
    func getStatus(): ConnectionStatus
}
```

### 4. 中间件系统

```cangjie
// 中间件接口
public interface Middleware {
    func beforeRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcRequest>
    func afterResponse(response: JsonRpcResponse): JsonRpcResult<JsonRpcResponse>
    func onError(error: JsonRpcError, context: RequestContext): JsonRpcResult<JsonRpcError>
    func getName(): String
    func getPriority(): Int32
}

// 中间件链管理
public class MiddlewareChain {
    let middlewares: ArrayList<Middleware>
    
    public func addMiddleware(middleware: Middleware): Unit
    public func removeMiddleware(middleware: Middleware): Bool
    public func processRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcRequest>
    public func processResponse(response: JsonRpcResponse): JsonRpcResult<JsonRpcResponse>
}
```

### 5. 处理器系统

```cangjie
// 请求处理器接口
public interface JsonRpcHandler {
    func handleRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcResponse>
    func handleNotification(notification: JsonRpcNotification): JsonRpcResult<Unit>
    func getSupportedMethods(): ArrayList<String>
    func supportsMethod(method: String): Bool
}

// 处理器统计信息
public struct HandlerStats {
    public let requestHandlerCount: UInt32
    public let notificationHandlerCount: UInt32
    public let totalRequests: UInt64
    public let totalNotifications: UInt64
    
    public func getTotalHandlerCount(): UInt32
}
```

## 性能优化设计

### 1. 解析优化

- **高效解析**: 使用优化的JSON解析算法
- **缓存机制**: 缓存常用的解析结果
- **批处理优化**: 专门优化批量消息处理

### 2. 内存管理

- **最小分配**: 减少不必要的内存分配
- **对象重用**: 重用消息对象和缓冲区
- **延迟初始化**: 按需创建对象

### 3. 序列化优化

- **直接序列化**: 避免中间表示
- **模板缓存**: 缓存序列化模板
- **批量操作**: 优化批量序列化性能

## 测试架构

### 单元测试覆盖

- **核心消息测试**: `src/core/message_test.cj` (18个测试用例)
- **解析器测试**: `src/codec/parser_test.cj` (20个测试用例)  
- **服务器测试**: `src/server/server_test.cj` (21个测试用例)

### 性能基准测试

- **序列化基准**: 测试各类消息的序列化性能
- **解析基准**: 测试不同消息格式的解析性能
- **服务器基准**: 测试服务器处理性能
- **错误处理基准**: 测试错误处理路径性能

### 测试策略

1. **组件级测试**: 每个模块独立测试
2. **集成测试**: 完整的请求-响应循环测试
3. **性能测试**: 确保性能目标达成
4. **兼容性测试**: 确保JSON-RPC 2.0规范完全兼容

## 扩展点设计

### 1. 自定义传输

通过实现Transport接口支持新的传输方式：
- TCP传输
- HTTP传输  
- WebSocket传输
- 自定义协议传输

### 2. 中间件插件

通过中间件系统添加横切关注点：
- 身份验证和授权
- 日志记录和审计
- 性能监控和度量
- 请求限流和熔断

### 3. 处理器扩展

- 自定义方法处理器
- 复合处理器组合
- 异步处理器支持
- 流式处理器

### 4. 错误处理定制

- 自定义错误类型
- 错误转换和映射
- 本地化错误消息
- 错误恢复策略

## 配置和管理

### 配置系统

```cangjie
public struct ServerConfig {
    public let maxBatchSize: UInt32 = 100
    public let requestTimeout: Duration = Duration.seconds(30)
    public let maxConcurrentRequests: UInt32 = 1000
    public let enableMetrics: Bool = false
    public let enableMiddleware: Bool = true
}

public struct ParserConfig {
    public let maxDepth: UInt32 = 64
    public let maxStringLength: UInt64 = 1_000_000
    public let strictMode: Bool = true
    public let allowComments: Bool = false
}
```

### 统计和监控

```cangjie
public struct ServerStats {
    public let requestsProcessed: UInt64
    public let notificationsProcessed: UInt64
    public let errorsEncountered: UInt64
    public let averageResponseTime: Duration
    public let uptime: Duration
}
```

## 部署和运维

### 可观测性

- **结构化日志**: 统一的日志格式和级别
- **指标收集**: 性能指标和错误统计  
- **健康检查**: 系统健康状态监控

### 配置管理

- **分层配置**: 支持不同环境的配置
- **配置验证**: 启动时验证配置有效性
- **热配置**: 支持运行时配置更新

## 向后兼容性

### 兼容性保证

1. **API兼容性**: 现有公共API保持稳定
2. **行为兼容性**: 相同输入产生相同输出
3. **配置兼容性**: 现有配置继续有效

### 版本策略

- **语义化版本**: 遵循语义化版本规范
- **渐进式升级**: 支持平滑升级路径
- **弃用警告**: 提前通知API变更

这个架构设计为JSON-RPC 2.0库提供了一个坚实、可扩展的基础，同时保持了向后兼容性和高性能。通过模块化设计和清晰的接口抽象，库可以轻松扩展以满足不同应用场景的需求。