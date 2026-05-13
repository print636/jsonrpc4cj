package jsonrpc.codec

import stdx.encoding.json.*
import std.unittest.*
import std.unittest.testmacro.*
import jsonrpc.core.*

@Test
class ParserConfigTests {
    @TestCase
    func testDefaultConfig() {
        let config = ParserConfig()
        @Expect(config.maxDepth, UInt32(64))
        @Expect(config.maxStringLength, UInt64(1_000_000))
        @Assert(config.strictMode)
        @Assert(!config.allowComments)
    }

    @TestCase
    func testCustomConfig() {
        let config = ParserConfig(maxDepth: 32, maxStringLength: 500_000, strictMode: false, allowComments: true)
        @Expect(config.maxDepth, UInt32(32))
        @Expect(config.maxStringLength, UInt64(500_000))
        @Assert(!config.strictMode)
        @Assert(config.allowComments)
    }
}

@Test
class JsonRpcParserTests {
    @TestCase
    func testParseValidRequest() {
        let parser = JsonRpcParser()
        let jsonStr = '{"jsonrpc":"2.0","method":"test","id":"1"}'

        match (parser.parse(jsonStr)) {
            case JsonRpcResult.Success(JsonRpcMessage.Request(req)) =>
                @Expect(req.method, "test")
                @Expect(req.id, RequestId.StringId("1"))
                @Assert(req.params.isNone())
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testParseValidNotification() {
        let parser = JsonRpcParser()
        let jsonStr = '{"jsonrpc":"2.0","method":"notify"}'

        match (parser.parse(jsonStr)) {
            case JsonRpcResult.Success(JsonRpcMessage.Notification(notif)) =>
                @Expect(notif.method, "notify")
                @Assert(notif.params.isNone())
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testParseValidResponse() {
        let parser = JsonRpcParser()
        let jsonStr = '{"jsonrpc":"2.0","result":"success","id":"1"}'

        match (parser.parse(jsonStr)) {
            case JsonRpcResult.Success(JsonRpcMessage.Response(resp)) =>
                @Assert(resp.isSuccess())
                @Assert(resp.result.isSome())
                @Expect(resp.id, RequestId.StringId("1"))
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testParseInvalidJson() {
        let parser = JsonRpcParser()
        let invalidJson = '{"jsonrpc":"2.0","method":'

        match (parser.parse(invalidJson)) {
            case JsonRpcResult.ParseError(_) => @Assert(true)
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testParseMissingJsonrpcField() {
        let parser = JsonRpcParser()
        let jsonStr = '{"method":"test","id":"1"}'

        match (parser.parse(jsonStr)) {
            case JsonRpcResult.ValidationError(_) => @Assert(true)
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testParseInvalidJsonrpcVersion() {
        let parser = JsonRpcParser()
        let jsonStr = '{"jsonrpc":"1.0","method":"test","id":"1"}'

        match (parser.parse(jsonStr)) {
            case JsonRpcResult.ValidationError(_) => @Assert(true)
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testParseRequestWithParams() {
        let parser = JsonRpcParser()
        let jsonStr = '{"jsonrpc":"2.0","method":"add","params":[1,2],"id":"1"}'

        match (parser.parse(jsonStr)) {
            case JsonRpcResult.Success(JsonRpcMessage.Request(req)) =>
                @Expect(req.method, "add")
                @Assert(req.params.isSome())
                match (req.params) {
                    case Some(params) => match (params.kind()) {
                        case JsonKind.JsArray => @Assert(true)
                        case _ => @Assert(false)
                    }
                    case None => @Assert(false)
                }
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testParseErrorResponse() {
        let parser = JsonRpcParser()
        let jsonStr = '{"jsonrpc":"2.0","error":{"code":-32601,"message":"Method not found"},"id":"1"}'

        match (parser.parse(jsonStr)) {
            case JsonRpcResult.Success(JsonRpcMessage.Response(resp)) =>
                @Assert(resp.isError())
                @Assert(resp.error.isSome())
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testParseBatchRequest() {
        let parser = JsonRpcParser()
        let jsonStr = '[{"jsonrpc":"2.0","method":"test1","id":"1"},{"jsonrpc":"2.0","method":"test2","id":"2"}]'

        match (parser.parseBatch(jsonStr)) {
            case JsonRpcResult.Success(messages) =>
                @Expect(messages.size, 2)
                match (messages.get(0)) {
                    case Some(JsonRpcMessage.Request(req)) => @Expect(req.method, "test1")
                    case _ => @Assert(false)
                }
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testParseEmptyBatch() {
        let parser = JsonRpcParser()
        let jsonStr = "[]"

        match (parser.parseBatch(jsonStr)) {
            case JsonRpcResult.ValidationError(_) => @Assert(true)
            case _ => @Assert(false)
        }
    }
}

@Test
class JsonRpcParserFactoryTests {
    @TestCase
    func testCreateSuccessResponse() {
        let result = JsonString("success")
        let id = RequestId.StringId("1")
        let response = JsonRpcParser.createSuccessResponse(result, id)

        @Assert(response.isSuccess())
        @Expect(response.id, id)
        match (response.result) {
            case Some(r) => match (r.kind()) {
                case JsonKind.JsString => @Assert(true)
                case _ => @Assert(false)
            }
            case None => @Assert(false)
        }
    }

    @TestCase
    func testCreateErrorResponse() {
        let error = JsonRpcError.methodNotFound("test")
        let id = RequestId.NumberId(1)
        let response = JsonRpcParser.createErrorResponse(error, id)

        @Assert(response.isError())
        @Expect(response.id, id)
    }

    @TestCase
    func testCreateMethodNotFoundResponse() {
        let id = RequestId.StringId("1")
        let response = JsonRpcParser.createMethodNotFoundResponse(id)

        @Assert(response.isError())
        match (response.error) {
            case Some(err) => @Expect(err.getCode(), Int64(-32601))
            case None => @Assert(false)
        }
    }

    @TestCase
    func testCreateParseErrorResponse() {
        let response = JsonRpcParser.createParseErrorResponse()

        @Assert(response.isError())
        @Expect(response.id, RequestId.NullId)
        match (response.error) {
            case Some(err) => @Expect(err.getCode(), Int64(-32700))
            case None => @Assert(false)
        }
    }

    @TestCase
    func testCreateInvalidRequestResponse() {
        let response = JsonRpcParser.createInvalidRequestResponse()

        @Assert(response.isError())
        @Expect(response.id, RequestId.NullId)
        match (response.error) {
            case Some(err) => @Expect(err.getCode(), Int64(-32600))
            case None => @Assert(false)
        }
    }
}

@Test
class JsonRpcParserValidationTests {
    @TestCase
    func testValidateValidRequest() {
        let parser = JsonRpcParser()
        let requestJson = JsonObject()
        requestJson.put("jsonrpc", JsonString("2.0"))
        requestJson.put("method", JsonString("test"))
        requestJson.put("id", JsonString("1"))

        match (parser.validateRequest(requestJson)) {
            case JsonRpcResult.Success(_) => @Assert(true)
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testValidateValidResponse() {
        let parser = JsonRpcParser()
        let responseJson = JsonObject()
        responseJson.put("jsonrpc", JsonString("2.0"))
        responseJson.put("result", JsonString("success"))
        responseJson.put("id", JsonString("1"))

        match (parser.validateResponse(responseJson)) {
            case JsonRpcResult.Success(_) => @Assert(true)
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testValidateValidNotification() {
        let parser = JsonRpcParser()
        let notifJson = JsonObject()
        notifJson.put("jsonrpc", JsonString("2.0"))
        notifJson.put("method", JsonString("notify"))

        match (parser.validateNotification(notifJson)) {
            case JsonRpcResult.Success(_) => @Assert(true)
            case _ => @Assert(false)
        }
    }
}
