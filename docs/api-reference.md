# JSON-RPC 2.0 库API参考文档

本文档提供了仓颉JSON-RPC 2.0库的完整API参考。

## 核心类型

### JsonRpcResult<T>

统一的结果类型，用于错误处理。

```cangjie
public enum JsonRpcResult<T> {
    | Success(T)
    | ProtocolError(JsonRpcError)
    | TransportError(TransportError) 
    | ParseError(String)
    | ValidationError(String)
    
    // 方法
    public func isSuccess(): Bool
    public func isError(): Bool
    public func unwrap(): T                    // 可能抛出异常
    public func unwrapOr(default: T): T
    public func map<U>(f: (T) -> U): JsonRpcResult<U>
    public func flatMap<U>(f: (T) -> JsonRpcResult<U>): JsonRpcResult<U>
}
```

### RequestId

JSON-RPC请求ID类型。

```cangjie
public enum RequestId <: ToString & Hashable & Equatable<RequestId> {
    | StringId(String)
    | NumberId(Int64) 
    | NullId
    
    // 方法
    public func toString(): String
    public func hashCode(): Int64
    public func op_eq(other: RequestId): Bool
    public func toJsonValue(): JsonValue
    public static func from(json: JsonValue): Option<RequestId>
}
```

### JsonRpcError

增强的错误类型系统。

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
    
    // 方法
    public func getCode(): Int64
    public func getMessage(): String
    public func getData(): Option<JsonValue>
    public func toJsonValue(): JsonValue
    public static func from(json: JsonValue): Option<JsonRpcError>
}
```

## 消息类型

### JsonRpcRequest

JSON-RPC请求消息。

```cangjie
public struct JsonRpcRequest {
    public let jsonrpc: String = "2.0"
    public let method: String
    public let params: Option<JsonValue>
    public let id: RequestId
    
    // 构造函数
    public init(id: RequestId, method: String, params: Option<JsonValue>)
    
    // 方法
    public func toJsonValue(): JsonValue
    public func toString(): String
    public static func from(json: JsonValue): JsonRpcResult<JsonRpcRequest>
    
    // 验证
    public func validate(): JsonRpcResult<Unit>
}
```

### JsonRpcResponse

JSON-RPC响应消息。

```cangjie
public struct JsonRpcResponse {
    public let jsonrpc: String = "2.0"
    public let result: Option<JsonValue>
    public let error: Option<JsonRpcError>
    public let id: RequestId
    
    // 构造函数
    public init(id: RequestId, result: Option<JsonValue>, error: Option<JsonRpcError>)
    public static func success(id: RequestId, result: JsonValue): JsonRpcResponse
    public static func error(id: RequestId, error: JsonRpcError): JsonRpcResponse
    
    // 方法
    public func toJsonValue(): JsonValue
    public func toString(): String
    public static func from(json: JsonValue): JsonRpcResult<JsonRpcResponse>
    
    // 状态检查
    public func isSuccess(): Bool
    public func isError(): Bool
}
```

### JsonRpcNotification

JSON-RPC通知消息。

```cangjie
public struct JsonRpcNotification {
    public let jsonrpc: String = "2.0"
    public let method: String
    public let params: Option<JsonValue>
    
    // 构造函数
    public init(method: String, params: Option<JsonValue>)
    
    // 方法
    public func toJsonValue(): JsonValue
    public func toString(): String
    public static func from(json: JsonValue): JsonRpcResult<JsonRpcNotification>
}
```

### JsonRpcMessage

统一消息类型。

```cangjie
public enum JsonRpcMessage {
    | Request(JsonRpcRequest)
    | Response(JsonRpcResponse) 
    | Notification(JsonRpcNotification)
    
    // 方法
    public func toString(): String
    public func toJsonValue(): JsonValue
    public func getType(): MessageType
}
```

## 传输层

### Transport

传输层抽象接口。

```cangjie
public interface Transport {
    func send(data: String): JsonRpcResult<Unit>
    func receive(): JsonRpcResult<Option<String>>
    func close(): JsonRpcResult<Unit>
    func isConnected(): Bool
    func getTransportInfo(): TransportInfo
}
```

### StdioTransport

标准输入输出传输实现。

```cangjie
public class StdioTransport <: Transport {
    public init()
    
    // Transport接口实现
    public func send(data: String): JsonRpcResult<Unit>
    public func receive(): JsonRpcResult<Option<String>>
    public func close(): JsonRpcResult<Unit>
    public func isConnected(): Bool
    public func getTransportInfo(): TransportInfo
    
    // 特定方法
    public func flush(): JsonRpcResult<Unit>
    public func setBuffering(enabled: Bool): Unit
}
```

### ConnectionManager

连接管理器。

```cangjie
public interface ConnectionManager {
    func connect(): JsonRpcResult<Unit>
    func disconnect(): JsonRpcResult<Unit>
    func reconnect(): JsonRpcResult<Unit>
    func getStatus(): ConnectionStatus
    func addConnectionListener(listener: ConnectionListener): Unit
    func removeConnectionListener(listener: ConnectionListener): Unit
}
```

## 服务端API

### JsonRpcHandler

请求处理器接口。

```cangjie
public interface JsonRpcHandler {
    func handleRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcResponse>
    func handleNotification(notification: JsonRpcNotification): JsonRpcResult<Unit>
    func getSupportedMethods(): ArrayList<String>
}
```

### SimpleJsonRpcHandler

简单的基于HashMap的处理器实现。

```cangjie
public class SimpleJsonRpcHandler <: JsonRpcHandler {
    // 构造函数
    public init()
    
    // 方法注册
    public func registerMethod(method: String, handler: (Option<JsonValue>) -> JsonRpcResult<JsonValue>): Unit
    public func registerNotification(method: String, handler: (Option<JsonValue>) -> JsonRpcResult<Unit>): Unit
    public func unregisterMethod(method: String): Bool
    public func unregisterNotification(method: String): Bool
    
    // JsonRpcHandler接口实现
    public func handleRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcResponse>
    public func handleNotification(notification: JsonRpcNotification): JsonRpcResult<Unit>
    public func getSupportedMethods(): ArrayList<String>
    
    // 工具方法
    public func hasMethod(method: String): Bool
    public func hasNotificationHandler(method: String): Bool
}
```

### JsonRpcServer

JSON-RPC服务器。

```cangjie
public class JsonRpcServer {
    // 构造函数
    public init(handler: JsonRpcHandler, transport: Transport)
    public init(handler: JsonRpcHandler) // 使用StdioTransport
    
    // 消息处理
    public func processMessage(jsonStr: String): JsonRpcResult<Option<String>>
    public func processBatchMessage(jsonStr: String): JsonRpcResult<Option<String>>
    public func processJsonValue(json: JsonValue): JsonRpcResult<Option<JsonValue>>
    
    // 服务器控制
    public func start(): JsonRpcResult<Unit>
    public func stop(): JsonRpcResult<Unit>
    public func isRunning(): Bool
    
    // 中间件支持
    public func addMiddleware(middleware: Middleware): Unit
    public func removeMiddleware(middleware: Middleware): Bool
    
    // 配置
    public func setMaxBatchSize(size: UInt32): Unit
    public func setRequestTimeout(timeout: Duration): Unit
}
```

### Middleware

中间件接口。

```cangjie
public interface Middleware {
    func beforeRequest(request: JsonRpcRequest): JsonRpcResult<JsonRpcRequest>
    func afterResponse(response: JsonRpcResponse): JsonRpcResult<JsonRpcResponse>
    func onError(error: JsonRpcError, context: RequestContext): JsonRpcResult<JsonRpcError>
    func getName(): String
    func getPriority(): Int32  // 数字越小优先级越高
}
```

## 客户端API

### JsonRpcClient

JSON-RPC客户端。

```cangjie
public class JsonRpcClient {
    // 构造函数
    public init(transport: Transport)
    public init() // 使用StdioTransport
    
    // 请求发送
    public func sendRequest(method: String, params: Option<JsonValue>): JsonRpcResult<RequestId>
    public func sendNotification(method: String, params: Option<JsonValue>): JsonRpcResult<Unit>
    public func sendBatchRequests(requests: ArrayList<(String, Option<JsonValue>)>): JsonRpcResult<ArrayList<RequestId>>
    public func sendBatch(items: ArrayList<JsonRpcMessage>): JsonRpcResult<ArrayList<RequestId>>
    
    // 响应处理
    public func readResponse(): JsonRpcResult<ClientResult>
    public func readResponseWithTimeout(timeout: Duration): JsonRpcResult<ClientResult>
    public func processResponse(responseStr: String): JsonRpcResult<ClientResult>
    
    // 请求跟踪
    public func isPending(id: RequestId): Bool
    public func getPendingRequests(): ArrayList<RequestId>
    public func clearPendingRequest(id: RequestId): Option<String>
    public func clearAllPending(): Unit
    
    // 连接管理
    public func connect(): JsonRpcResult<Unit>
    public func disconnect(): JsonRpcResult<Unit>
    public func isConnected(): Bool
    
    // 配置
    public func setRequestTimeout(timeout: Duration): Unit
    public func setMaxPendingRequests(count: UInt32): Unit
}
```

### ClientResult

客户端操作结果。

```cangjie
public enum ClientResult {
    | SingleResponse(JsonRpcResponse)
    | BatchResponse(ArrayList<JsonRpcResponse>)
    | ConnectionClosed
    | Timeout
    | Error(String)
    
    // 方法
    public func isSuccess(): Bool
    public func isError(): Bool
    public func getError(): Option<String>
    public func getResponse(): Option<JsonRpcResponse>
    public func getBatchResponse(): Option<ArrayList<JsonRpcResponse>>
}
```

## 编解码器

### JsonRpcParser

JSON-RPC消息解析器。

```cangjie
public class JsonRpcParser {
    // 构造函数
    public init()
    public init(config: ParserConfig)
    
    // 解析方法
    public func parse(jsonStr: String): JsonRpcResult<JsonRpcMessage>
    public func parseFromJsonValue(json: JsonValue): JsonRpcResult<JsonRpcMessage>
    public func parseBatch(jsonStr: String): JsonRpcResult<ArrayList<JsonRpcMessage>>
    
    // 验证方法
    public func validateRequest(json: JsonValue): JsonRpcResult<Unit>
    public func validateResponse(json: JsonValue): JsonRpcResult<Unit>
    public func validateNotification(json: JsonValue): JsonRpcResult<Unit>
    
    // 工厂方法
    public static func createSuccessResponse(result: JsonValue, id: RequestId): JsonRpcResponse
    public static func createErrorResponse(error: JsonRpcError, id: RequestId): JsonRpcResponse
    public static func createMethodNotFoundResponse(id: RequestId): JsonRpcResponse
    public static func createInvalidParamsResponse(id: RequestId): JsonRpcResponse
    public static func createInternalErrorResponse(id: RequestId, message: String = "Internal error"): JsonRpcResponse
    public static func createParseErrorResponse(): JsonRpcResponse
    public static func createInvalidRequestResponse(): JsonRpcResponse
}
```

### JsonRpcSerializer

JSON-RPC消息序列化器。

```cangjie
public class JsonRpcSerializer {
    // 构造函数
    public init()
    public init(config: SerializerConfig)
    
    // 序列化方法
    public func serialize(message: JsonRpcMessage): JsonRpcResult<String>
    public func serializeToJsonValue(message: JsonRpcMessage): JsonRpcResult<JsonValue>
    public func serializeBatch(messages: ArrayList<JsonRpcMessage>): JsonRpcResult<String>
    
    // 配置
    public func setIndented(enabled: Bool): Unit
    public func setEscapeUnicode(enabled: Bool): Unit
}
```

## 工具类

### IdGenerator

ID生成器。

```cangjie
public interface IdGenerator {
    func generateId(): RequestId
    func reset(): Unit
}

public class SequentialIdGenerator <: IdGenerator {
    public init()
    public init(startId: Int64)
    
    public func generateId(): RequestId
    public func reset(): Unit
    public func setNextId(id: Int64): Unit
}

public class UuidIdGenerator <: IdGenerator {
    public init()
    
    public func generateId(): RequestId
    public func reset(): Unit
}
```

### BatchProcessor

批处理工具。

```cangjie
public class BatchProcessor {
    // 构造函数
    public init()
    public init(maxBatchSize: UInt32)
    
    // 批处理方法
    public func addMessage(message: JsonRpcMessage): Bool
    public func processBatch(handler: JsonRpcHandler): JsonRpcResult<ArrayList<JsonRpcResponse>>
    public func clear(): Unit
    
    // 状态查询
    public func size(): UInt32
    public func isEmpty(): Bool
    public func isFull(): Bool
    
    // 配置
    public func setMaxBatchSize(size: UInt32): Unit
    public func getMaxBatchSize(): UInt32
}
```

### JsonRpcClientHelper

客户端帮助工具。

```cangjie
public class JsonRpcClientHelper {
    // 参数创建
    public static func createParams(params: ArrayList<(String, JsonValue)>): JsonValue
    public static func createParamsArray(params: ArrayList<JsonValue>): JsonValue
    
    // 便捷参数创建
    public static func stringParam(value: String): JsonValue
    public static func numberParam(value: Int64): JsonValue
    public static func floatParam(value: Float64): JsonValue
    public static func boolParam(value: Bool): JsonValue
    public static func nullParam(): JsonValue
    
    // 复合参数创建
    public static func objectParam(fields: HashMap<String, JsonValue>): JsonValue
    public static func arrayParam(items: ArrayList<JsonValue>): JsonValue
}
```

## 配置类型

### ParserConfig

解析器配置。

```cangjie
public struct ParserConfig {
    public let maxDepth: UInt32 = 64
    public let maxStringLength: UInt64 = 1_000_000
    public let strictMode: Bool = true
    public let allowComments: Bool = false
    
    public init()
    public init(maxDepth: UInt32, maxStringLength: UInt64, strictMode: Bool, allowComments: Bool)
}
```

### SerializerConfig

序列化器配置。

```cangjie
public struct SerializerConfig {
    public let indented: Bool = false
    public let escapeUnicode: Bool = false
    public let skipNullFields: Bool = false
    
    public init()
    public init(indented: Bool, escapeUnicode: Bool, skipNullFields: Bool)
}
```

### ServerConfig

服务器配置。

```cangjie
public struct ServerConfig {
    public let maxBatchSize: UInt32 = 100
    public let requestTimeout: Duration = Duration.seconds(30)
    public let maxConcurrentRequests: UInt32 = 1000
    public let enableMetrics: Bool = false
    
    public init()
}
```

### ClientConfig

客户端配置。

```cangjie
public struct ClientConfig {
    public let requestTimeout: Duration = Duration.seconds(30)
    public let maxPendingRequests: UInt32 = 1000
    public let retryCount: UInt32 = 3
    public let enableKeepAlive: Bool = true
    
    public init()
}
```

## 错误和异常

### JsonRpcException

JSON-RPC异常基类。

```cangjie
public class JsonRpcException <: Exception {
    public let error: JsonRpcError
    
    public init(error: JsonRpcError)
    public init(message: String)
    
    public func getError(): JsonRpcError
    public func getMessage(): String
}
```

### TransportException

传输异常。

```cangjie
public class TransportException <: JsonRpcException {
    public let transportError: TransportError
    
    public init(error: TransportError)
    public func getTransportError(): TransportError
}
```

## 示例用法

### 基本服务器

```cangjie
// 创建处理器
let handler = SimpleJsonRpcHandler()
handler.registerMethod("add", { params =>
    // 实现加法逻辑
    JsonRpcResult.Success(JsonInt(42))
})

// 创建服务器
let server = JsonRpcServer(handler)

// 处理消息
let response = server.processMessage(`{"jsonrpc":"2.0","method":"add","params":[1,2],"id":1}`)
```

### 基本客户端

```cangjie
// 创建客户端
let client = JsonRpcClient()

// 发送请求
let id = client.sendRequest("add", Some(JsonArray([JsonInt(1), JsonInt(2)])))
match (id) {
    case JsonRpcResult.Success(requestId) =>
        // 等待响应
        let result = client.readResponse()
    case JsonRpcResult.Error(err) =>
        println("Error: ${err}")
}
```

这个API参考文档提供了完整的接口定义和使用方法，为开发者使用JSON-RPC 2.0库提供了详细的指导。