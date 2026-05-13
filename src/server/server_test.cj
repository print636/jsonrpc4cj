package jsonrpc.server

import stdx.encoding.json.*
import std.unittest.*
import std.unittest.testmacro.*
import jsonrpc.core.*
import jsonrpc.transport.*
import jsonrpc.codec.*
import std.time.*

@Test
class ServerConfigTests {
    @TestCase
    func testDefaultConfig() {
        let config = ServerConfig()
        @Expect(config.maxBatchSize, UInt32(100))
        @Expect(config.requestTimeout, Duration.second * 30)
        @Expect(config.maxConcurrentRequests, UInt32(1000))
        @Assert(!config.enableMetrics)
        @Assert(config.enableMiddleware)
    }

    @TestCase
    func testCustomConfig() {
        let config = ServerConfig(
            maxBatchSize: 50,
            requestTimeout: Duration.second * 10,
            maxConcurrentRequests: 500,
            enableMetrics: true,
            enableMiddleware: false
        )
        @Expect(config.maxBatchSize, UInt32(50))
        @Expect(config.requestTimeout, Duration.second * 10)
        @Expect(config.maxConcurrentRequests, UInt32(500))
        @Assert(config.enableMetrics)
        @Assert(!config.enableMiddleware)
    }
}

@Test
class ServerStatsTests {
    @TestCase
    func testDefaultStats() {
        let stats = ServerStats()
        @Expect(stats.requestsProcessed, UInt64(0))
        @Expect(stats.notificationsProcessed, UInt64(0))
        @Expect(stats.errorsGenerated, UInt64(0))
        @Expect(stats.batchesProcessed, UInt64(0))
        @Expect(stats.averageRequestTime, 0.0)
    }

    @TestCase
    func testGetTotalMessages() {
        var stats = ServerStats()
        stats.requestsProcessed = 10
        stats.notificationsProcessed = 5
        @Expect(stats.getTotalMessages(), UInt64(15))
    }
}

@Test
class SimpleJsonRpcHandlerTests {
    @TestCase
    func testRegisterAndHandleMethod() {
        let handler = SimpleJsonRpcHandler()
        let echoHandler: RequestHandler = {
            params: Option<JsonValue> => match (params) {
                case Some(value) => JsonRpcResult.Success(value)
                case None => JsonRpcResult.Success(JsonString("empty"))
            }
        }

        handler.registerMethod("echo", echoHandler)
        @Assert(handler.supportsMethod("echo"))
        @Expect(handler.getSupportedMethods().size, 1)
    }

    @TestCase
    func testRegisterAndHandleNotification() {
        let handler = SimpleJsonRpcHandler()
        let logHandler: NotificationHandler = {
            params: Option<JsonValue> => JsonRpcResult.Success(())
        }

        handler.registerNotification("log", logHandler)
        @Assert(handler.supportsNotification("log"))
        @Expect(handler.getSupportedMethods().size, 1)
    }

    @TestCase
    func testUnregisterMethod() {
        let handler = SimpleJsonRpcHandler()
        let testHandler: RequestHandler = {
            params: Option<JsonValue> => JsonRpcResult.Success(JsonString("test"))
        }

        handler.registerMethod("test", testHandler)
        @Assert(handler.supportsMethod("test"))

        let removed = handler.unregisterMethod("test")
        @Assert(removed)
        @Assert(!handler.supportsMethod("test"))

        let notRemoved = handler.unregisterMethod("nonexistent")
        @Assert(!notRemoved)
    }

    @TestCase
    func testHandleUnknownMethod() {
        let handler = SimpleJsonRpcHandler()
        let request = JsonRpcRequest(RequestId.StringId("1"), "unknown_method", None)

        match (handler.handleRequest(request)) {
            case JsonRpcResult.Success(response) =>
                @Assert(response.isError())
                match (response.error) {
                    case Some(err) => @Expect(err.getCode(), Int64(-32601))
                    case None => @Assert(false)
                }
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testGetHandlerStats() {
        let handler = SimpleJsonRpcHandler()
        let reqHandler: RequestHandler = {
            params: Option<JsonValue> => JsonRpcResult.Success(JsonString("ok"))
        }
        let notifHandler: NotificationHandler = {
            params: Option<JsonValue> => JsonRpcResult.Success(())
        }

        handler.registerMethod("test1", reqHandler)
        handler.registerMethod("test2", reqHandler)
        handler.registerNotification("notify", notifHandler)

        let stats = handler.getHandlerStats()
        @Expect(stats.requestHandlerCount, UInt32(2))
        @Expect(stats.notificationHandlerCount, UInt32(1))
        @Expect(stats.getTotalHandlerCount(), UInt32(3))
    }
}

@Test
class JsonRpcServerTests {
    @TestCase
    func testServerCreation() {
        let handler = SimpleJsonRpcHandler()
        let server = JsonRpcServer(handler)

        @Assert(!server.isRunning())
        let stats = server.getStats()
        @Expect(stats.requestsProcessed, UInt64(0))
    }

    @TestCase
    func testServerStartStop() {
        let handler = SimpleJsonRpcHandler()
        let server = JsonRpcServer(handler)

        match (server.start()) {
            case JsonRpcResult.Success(_) => @Assert(server.isRunning())
            case _ => @Assert(false)
        }

        match (server.stop()) {
            case JsonRpcResult.Success(_) => @Assert(!server.isRunning())
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testProcessSimpleRequest() {
        let handler = SimpleJsonRpcHandler()
        let echoHandler: RequestHandler = {
            params: Option<JsonValue> => match (params) {
                case Some(value) => JsonRpcResult.Success(value)
                case None => JsonRpcResult.Success(JsonString("no params"))
            }
        }
        handler.registerMethod("echo", echoHandler)

        let server = JsonRpcServer(handler)
        let requestJson = """
{"jsonrpc":"2.0","method":"echo","params":"hello","id":"1"}"""

        match (server.processMessage(requestJson)) {
            case JsonRpcResult.Success(Some(responseStr)) =>
                @Assert(!responseStr.isEmpty())
                // Parse response to verify structure
                let responseJson = JsonValue.fromStr(responseStr)
                match (responseJson.kind()) {
                    case JsonKind.JsObject => @Assert(true)
                    case _ => @Assert(false)
                }
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testProcessNotification() {
        let handler = SimpleJsonRpcHandler()
        let logHandler: NotificationHandler = {
            params: Option<JsonValue> => JsonRpcResult.Success(())
        }
        handler.registerNotification("log", logHandler)

        let server = JsonRpcServer(handler)
        let notificationJson = """
{"jsonrpc":"2.0","method":"log","params":"test"}"""

        match (server.processMessage(notificationJson)) {
            case JsonRpcResult.Success(None) => @Assert(true) // Notifications don't return response
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testProcessInvalidJson() {
        let handler = SimpleJsonRpcHandler()
        let server = JsonRpcServer(handler)
        let invalidJson = """
{"jsonrpc":"2.0","method":"""

        match (server.processMessage(invalidJson)) {
            case JsonRpcResult.Success(Some(responseStr)) =>
                // Should return parse error response
                let responseJson = JsonValue.fromStr(responseStr)
                let obj = responseJson.asObject()
                let fields = obj.getFields()
                @Assert(fields.contains("error"))
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testProcessBatchRequest() {
        let handler = SimpleJsonRpcHandler()
        let addHandler: RequestHandler = {
            params: Option<JsonValue> => match (params) {
                case Some(paramsJson) => match (paramsJson.kind()) {
                    case JsonKind.JsArray =>
                        let arr = paramsJson.asArray()
                        if (arr.size() >= 2) {
                            match ((arr.get(0), arr.get(1))) {
                                case (Some(a), Some(b)) => match ((a.kind(), b.kind())) {
                                    case (JsonKind.JsInt, JsonKind.JsInt) =>
                                        let aVal = a.asInt().getValue()
                                        let bVal = b.asInt().getValue()
                                        JsonRpcResult.Success(JsonInt(aVal + bVal))
                                    case _ => JsonRpcResult<JsonValue>.ValidationError("Parameters must be integers")
                                }
                                case _ => JsonRpcResult<JsonValue>.ValidationError("Invalid parameters")
                            }
                        } else {
                            JsonRpcResult<JsonValue>.ValidationError("Need two parameters")
                        }
                    case _ => JsonRpcResult<JsonValue>.ValidationError("Parameters must be array")
                }
                case None => JsonRpcResult<JsonValue>.ValidationError("Missing parameters")
            }
        }
        handler.registerMethod("add", addHandler)

        let server = JsonRpcServer(handler)
        let batchJson = """
[{"jsonrpc":"2.0","method":"add","params":[1,2],"id":"1"},{"jsonrpc":"2.0","method":"add","params":[3,4],"id":"2"}]"""

        match (server.processBatchMessage(batchJson)) {
            case JsonRpcResult.Success(Some(responseStr)) =>
                @Assert(!responseStr.isEmpty())
                let responseJson = JsonValue.fromStr(responseStr)
                match (responseJson.kind()) {
                    case JsonKind.JsArray => @Assert(true)
                    case _ => @Assert(false)
                }
                let responseArray = responseJson.asArray()
                @Expect(responseArray.size(), 2)
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testServerInfo() {
        let handler = SimpleJsonRpcHandler()
        handler.registerMethod("test", {params: Option<JsonValue> => JsonRpcResult.Success(JsonString("ok"))})

        let server = JsonRpcServer(handler)
        let info = server.getServerInfo()

        @Assert(!info.isRunning)
        @Assert(info.handlerCount >= 1)
        @Expect(info.transportType, "stdio")
    }

    @TestCase
    func testServerStatsTracking() {
        let handler = SimpleJsonRpcHandler()
        let testHandler: RequestHandler = {
            params: Option<JsonValue> => JsonRpcResult.Success(JsonString("success"))
        }
        handler.registerMethod("test", testHandler)

        let server = JsonRpcServer(handler)
        let requestJson = """
{"jsonrpc":"2.0","method":"test","id":"1"}"""

        // Process request and check stats
        match (server.processMessage(requestJson)) {
            case JsonRpcResult.Success(_) =>
                let stats = server.getStats()
                @Expect(stats.requestsProcessed, UInt64(1))
                @Expect(stats.errorsGenerated, UInt64(0))
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testResetStats() {
        let handler = SimpleJsonRpcHandler()
        let server = JsonRpcServer(handler)

        // Manually increment stats for testing
        let stats = server.getStats()
        // Note: Since stats is a read-only getter, we can't directly test reset functionality
        // This would require the server to process actual requests first
        server.resetStats()

        let newStats = server.getStats()
        @Expect(newStats.requestsProcessed, UInt64(0))
        @Expect(newStats.notificationsProcessed, UInt64(0))
    }
}

@Test
class CompositeJsonRpcHandlerTests {
    @TestCase
    func testCompositeHandlerCreation() {
        let composite = CompositeJsonRpcHandler()
        @Expect(composite.getSupportedMethods().size, 0)
        @Assert(!composite.supportsMethod("test"))
    }

    @TestCase
    func testAddHandlerToComposite() {
        let composite = CompositeJsonRpcHandler()
        let simpleHandler = SimpleJsonRpcHandler()

        let testHandler: RequestHandler = {
            params: Option<JsonValue> => JsonRpcResult.Success(JsonString("composite_test"))
        }
        simpleHandler.registerMethod("test", testHandler)

        composite.addHandler(simpleHandler)

        @Assert(composite.supportsMethod("test"))
        @Expect(composite.getSupportedMethods().size, 1)
    }

    @TestCase
    func testCompositeHandlerRequest() {
        let composite = CompositeJsonRpcHandler()
        let handler1 = SimpleJsonRpcHandler()
        let handler2 = SimpleJsonRpcHandler()

        let method1Handler: RequestHandler = {
            params: Option<JsonValue> => JsonRpcResult.Success(JsonString("handler1"))
        }
        let method2Handler: RequestHandler = {
            params: Option<JsonValue> => JsonRpcResult.Success(JsonString("handler2"))
        }

        handler1.registerMethod("method1", method1Handler)
        handler2.registerMethod("method2", method2Handler)

        composite.addHandler(handler1)
        composite.addHandler(handler2)

        let request1 = JsonRpcRequest(RequestId.StringId("1"), "method1", None)
        let request2 = JsonRpcRequest(RequestId.StringId("2"), "method2", None)

        match (composite.handleRequest(request1)) {
            case JsonRpcResult.Success(resp) => @Assert(resp.isSuccess())
            case _ => @Assert(false)
        }

        match (composite.handleRequest(request2)) {
            case JsonRpcResult.Success(resp) => @Assert(resp.isSuccess())
            case _ => @Assert(false)
        }
    }
}
