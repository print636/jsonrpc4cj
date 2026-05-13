package jsonrpc.core

import stdx.encoding.json.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
class RequestIdTests {
    @TestCase
    func testStringIdCreation() {
        let id = RequestId.StringId("test123")
        @Expect(id.toString(), "\"test123\"")
    }

    @TestCase
    func testNumberIdCreation() {
        let id = RequestId.NumberId(42)
        @Expect(id.toString(), "42")
    }

    @TestCase
    func testNullIdCreation() {
        let id = RequestId.NullId
        @Expect(id.toString(), "null")
    }

    @TestCase
    func testRequestIdEquality() {
        let id1 = RequestId.StringId("test")
        let id2 = RequestId.StringId("test")
        let id3 = RequestId.StringId("other")

        @Assert(id1 == id2)
        @Assert(id1 != id3)
        @Assert(RequestId.NullId == RequestId.NullId)
    }

    @TestCase
    func testRequestIdFromJson() {
        let stringJson = JsonString("test")
        let numberJson = JsonInt(123)
        let nullJson = JsonNull()

        @Expect(RequestId.from(stringJson), Some(RequestId.StringId("test")))
        @Expect(RequestId.from(numberJson), Some(RequestId.NumberId(123)))
        @Expect(RequestId.from(nullJson), Some(RequestId.NullId))
    }

    @TestCase
    func testRequestIdToJsonValue() {
        let stringId = RequestId.StringId("test")
        let numberId = RequestId.NumberId(42)
        let nullId = RequestId.NullId

        match (stringId.toJsonValue().kind()) {
            case JsonKind.JsString => @Assert(true)
            case _ => @Assert(false)
        }
        match (numberId.toJsonValue().kind()) {
            case JsonKind.JsInt => @Assert(true)
            case _ => @Assert(false)
        }
        match (nullId.toJsonValue().kind()) {
            case JsonKind.JsNull => @Assert(true)
            case _ => @Assert(false)
        }
    }
}

@Test
class JsonRpcRequestTests {
    @TestCase
    func testRequestCreation() {
        let request = JsonRpcRequest(RequestId.StringId("1"), "test_method", None)
        @Expect(request.method, "test_method")
        @Expect(request.id, RequestId.StringId("1"))
        @Assert(request.params.isNone())
    }

    @TestCase
    func testRequestWithParams() {
        let params = JsonArray([JsonString("param1"), JsonInt(42)])
        let request = JsonRpcRequest(RequestId.NumberId(1), "method_with_params", Some(params))

        @Expect(request.method, "method_with_params")
        @Assert(request.params.isSome())
    }

    @TestCase
    func testRequestValidation() {
        let validRequest = JsonRpcRequest(RequestId.StringId("1"), "valid_method", None)
        let emptyMethodRequest = JsonRpcRequest(RequestId.StringId("2"), "", None)
        let reservedMethodRequest = JsonRpcRequest(RequestId.StringId("3"), "rpc.internal", None)

        match (validRequest.validate()) {
            case JsonRpcResult.Success(_) => @Assert(true)
            case _ => @Assert(false)
        }

        match (emptyMethodRequest.validate()) {
            case JsonRpcResult.ValidationError(_) => @Assert(true)
            case _ => @Assert(false)
        }

        match (reservedMethodRequest.validate()) {
            case JsonRpcResult.ValidationError(_) => @Assert(true)
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testRequestSerialization() {
        let request = JsonRpcRequest(RequestId.StringId("1"), "test_method", None)
        let json = request.toJsonValue()

        match (json.kind()) {
            case JsonKind.JsObject => @Assert(true)
            case _ => @Assert(false)
        }
        let obj = json.asObject()
        let fields = obj.getFields()

        @Assert(fields.contains("jsonrpc"))
        @Assert(fields.contains("method"))
        @Assert(fields.contains("id"))
    }
}

@Test
class JsonRpcResponseTests {
    @TestCase
    func testSuccessResponse() {
        let result = JsonString("success")
        let response = JsonRpcResponse.success(RequestId.StringId("1"), result)

        @Assert(response.isSuccess())
        @Assert(!response.isError())
        @Assert(response.result.isSome())
        @Assert(response.error.isNone())
    }

    @TestCase
    func testErrorResponse() {
        let error = JsonRpcError.methodNotFound("test_method")
        let response = JsonRpcResponse.errorResponse(RequestId.StringId("1"), error)

        @Assert(response.isError())
        @Assert(!response.isSuccess())
        @Assert(response.result.isNone())
        @Assert(response.error.isSome())
    }

    @TestCase
    func testResponseSerialization() {
        let result = JsonString("test_result")
        let response = JsonRpcResponse.success(RequestId.NumberId(42), result)
        let json = response.toJsonValue()

        match (json.kind()) {
            case JsonKind.JsObject => @Assert(true)
            case _ => @Assert(false)
        }
        let obj = json.asObject()
        let fields = obj.getFields()

        @Assert(fields.contains("jsonrpc"))
        @Assert(fields.contains("result"))
        @Assert(fields.contains("id"))
        @Assert(!fields.contains("error"))
    }
}

@Test
class JsonRpcNotificationTests {
    @TestCase
    func testNotificationCreation() {
        let notification = JsonRpcNotification("notify_method", None)
        @Expect(notification.method, "notify_method")
        @Assert(notification.params.isNone())
    }

    @TestCase
    func testNotificationWithParams() {
        let params = JsonObject()
        params.put("key", JsonString("value"))
        let notification = JsonRpcNotification("notify_with_params", Some(params))

        @Expect(notification.method, "notify_with_params")
        @Assert(notification.params.isSome())
    }

    @TestCase
    func testNotificationSerialization() {
        let notification = JsonRpcNotification("test_notification", None)
        let json = notification.toJsonValue()

        match (json.kind()) {
            case JsonKind.JsObject => @Assert(true)
            case _ => @Assert(false)
        }
        let obj = json.asObject()
        let fields = obj.getFields()

        @Assert(fields.contains("jsonrpc"))
        @Assert(fields.contains("method"))
        @Assert(!fields.contains("id"))
    }
}

@Test
class JsonRpcMessageTests {
    @TestCase
    func testMessageTypes() {
        let request = JsonRpcRequest(RequestId.StringId("1"), "test", None)
        let response = JsonRpcResponse.success(RequestId.StringId("1"), JsonString("ok"))
        let notification = JsonRpcNotification("notify", None)

        let reqMessage = JsonRpcMessage.Request(request)
        let respMessage = JsonRpcMessage.Response(response)
        let notifMessage = JsonRpcMessage.Notification(notification)

        match (reqMessage.getType()) {
            case MessageType.Request => @Assert(true)
            case _ => @Assert(false)
        }
        match (respMessage.getType()) {
            case MessageType.Response => @Assert(true)
            case _ => @Assert(false)
        }
        match (notifMessage.getType()) {
            case MessageType.Notification => @Assert(true)
            case _ => @Assert(false)
        }
    }

    @TestCase
    func testMessageSerialization() {
        let request = JsonRpcRequest(RequestId.StringId("1"), "test", None)
        let message = JsonRpcMessage.Request(request)

        let json = message.toJsonValue()
        let jsonStr = message.toString()

        match (json.kind()) {
            case JsonKind.JsObject => @Assert(true)
            case _ => @Assert(false)
        }
        @Assert(!jsonStr.isEmpty())
    }
}
