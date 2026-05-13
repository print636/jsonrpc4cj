package jsonrpc.benchmark

import stdx.encoding.json.*
import std.unittest.*
import std.unittest.testmacro.*
import std.time.*
import jsonrpc.core.*
import jsonrpc.codec.*
import jsonrpc.server.*
import jsonrpc.transport.*

// JSON-RPC Message Serialization Benchmarks
@Test
class MessageSerializationBenchmarks {
    var result: String = ""

    @Bench
    func benchmarkRequestSerialization() {
        let request = JsonRpcRequest(RequestId.StringId("1"), "test_method", None)
        let json = request.toJsonValue()
        result = request.toString()
    }

    @Bench
    func benchmarkRequestWithParamsSerialization() {
        let params = JsonArray([JsonString("param1"), JsonInt(42), JsonBool(true)])
        let request = JsonRpcRequest(RequestId.NumberId(1), "method_with_params", Some(params))
        result = request.toString()
    }

    @Bench
    func benchmarkResponseSerialization() {
        let result = JsonString("success_result")
        let response = JsonRpcResponse.success(RequestId.StringId("1"), result)
        this.result = response.toString()
    }

    @Bench
    func benchmarkErrorResponseSerialization() {
        let error = JsonRpcError.methodNotFound("unknown_method")
        let response = JsonRpcResponse.errorResponse(RequestId.StringId("1"), error)
        result = response.toString()
    }

    @Bench
    func benchmarkNotificationSerialization() {
        let params = JsonObject()
        params.put("level", JsonString("info"))
        params.put("message", JsonString("Test notification"))
        let notification = JsonRpcNotification("log", Some(params))
        result = notification.toString()
    }
}

// JSON-RPC Message Parsing Benchmarks  
@Test
class MessageParsingBenchmarks {
    let requestJson = '{"jsonrpc":"2.0","method":"test","params":[1,2,3],"id":"123"}'
    let responseJson = '{"jsonrpc":"2.0","result":"success","id":"123"}'
    let errorJson = '{"jsonrpc":"2.0","error":{"code":-32601,"message":"Method not found"},"id":"123"}'
    let notificationJson = '{"jsonrpc":"2.0","method":"notify","params":{"level":"info"}}'
    let batchJson = '[{"jsonrpc":"2.0","method":"test1","id":"1"},{"jsonrpc":"2.0","method":"test2","id":"2"}]'

    var parseResult: Option<JsonRpcResult<JsonRpcMessage>> = None

    @Bench
    func benchmarkRequestParsing() {
        let parser = JsonRpcParser()
        parseResult = Some(parser.parse(requestJson))
    }

    @Bench
    func benchmarkResponseParsing() {
        let parser = JsonRpcParser()
        parseResult = Some(parser.parse(responseJson))
    }

    @Bench
    func benchmarkErrorResponseParsing() {
        let parser = JsonRpcParser()
        parseResult = Some(parser.parse(errorJson))
    }

    @Bench
    func benchmarkNotificationParsing() {
        let parser = JsonRpcParser()
        parseResult = Some(parser.parse(notificationJson))
    }

    @Bench
    func benchmarkBatchParsing() {
        let parser = JsonRpcParser()
        let batchResult = parser.parseBatch(batchJson)
    }
}

// JSON-RPC Server Performance Benchmarks
@Test
class ServerPerformanceBenchmarks {
    let handler = SimpleJsonRpcHandler()
    var server: JsonRpcServer
    var processResult: Option<JsonRpcResult<Option<String>>> = None

    public init() {
        // Setup echo handler
        let echoHandler: RequestHandler = {
            params => match (params) {
                case Some(value) => JsonRpcResult.Success(value)
                case None => JsonRpcResult.Success(JsonString("empty"))
            }
        }
        handler.registerMethod("echo", echoHandler)

        // Setup calculation handler
        let addHandler: RequestHandler = {
            params => match (params) {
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

        server = JsonRpcServer(handler)
    }

    @Bench
    func benchmarkSimpleRequestProcessing() {
        let requestJson = '{"jsonrpc":"2.0","method":"echo","params":"hello","id":"1"}'
        processResult = Some(server.processMessage(requestJson))
    }

    @Bench
    func benchmarkCalculationRequestProcessing() {
        let requestJson = '{"jsonrpc":"2.0","method":"add","params":[5,3],"id":"1"}'
        processResult = Some(server.processMessage(requestJson))
    }

    @Bench
    func benchmarkNotificationProcessing() {
        let notificationJson = '{"jsonrpc":"2.0","method":"echo","params":"notification"}'
        processResult = Some(server.processMessage(notificationJson))
    }

    @Bench
    func benchmarkInvalidRequestProcessing() {
        let invalidJson = '{"jsonrpc":"2.0","method":""}'
        processResult = Some(server.processMessage(invalidJson))
    }

    @Bench
    func benchmarkBatchRequestProcessing() {
        let batchJson = '[{"jsonrpc":"2.0","method":"add","params":[1,2],"id":"1"},{"jsonrpc":"2.0","method":"add","params":[3,4],"id":"2"}]'
        let batchResult = server.processBatchMessage(batchJson)
    }
}

// Handler Registration and Lookup Benchmarks
@Test
class HandlerBenchmarks {
    var handler: SimpleJsonRpcHandler
    var result: Bool = false

    public init() {
        handler = SimpleJsonRpcHandler()

        // Pre-register some methods for lookup benchmarks
        let simpleHandler: RequestHandler = {params => JsonRpcResult.Success(JsonString("ok"))}
        for (i in 0..100) {
            handler.registerMethod("method_${i}", simpleHandler)
        }
    }

    @Bench
    func benchmarkMethodRegistration() {
        let testHandler: RequestHandler = {params => JsonRpcResult.Success(JsonString("test"))}
        handler.registerMethod("new_method", testHandler)
        handler.unregisterMethod("new_method") // cleanup
    }

    @Bench
    func benchmarkMethodLookup() {
        result = handler.supportsMethod("method_50")
    }

    @Bench
    func benchmarkUnknownMethodLookup() {
        result = handler.supportsMethod("unknown_method_xyz")
    }

    @Bench
    func benchmarkGetSupportedMethods() {
        let methods = handler.getSupportedMethods()
        result = methods.size > 0
    }
}

// Error Handling Performance Benchmarks
@Test
class ErrorHandlingBenchmarks {
    var error: Option<JsonRpcError> = None
    var errorJson: String = ""

    @Bench
    func benchmarkStandardErrorCreation() {
        error = Some(JsonRpcError.methodNotFound("test_method"))
    }

    @Bench
    func benchmarkCustomErrorCreation() {
        let data = JsonObject()
        data.put("details", JsonString("Additional error information"))
        error = Some(JsonRpcError.custom(-32001, "Custom error message", data: Some(data)))
    }

    @Bench
    func benchmarkErrorSerialization() {
        let err = JsonRpcError.internalError(message: "Something went wrong")
        errorJson = err.toJsonValue().toString()
    }

    @Bench
    func benchmarkErrorResponseCreation() {
        let error = JsonRpcError.invalidParams(message: "Invalid parameter format")
        let response = JsonRpcResponse.errorResponse(RequestId.StringId("1"), error)
        errorJson = response.toString()
    }
}
