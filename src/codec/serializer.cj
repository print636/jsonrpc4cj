package jsonrpc.codec

import stdx.encoding.json.*
import std.collection.*
import jsonrpc.core.*

// Serializer configuration
public struct SerializerConfig {
    public let indented: Bool
    public let escapeUnicode: Bool
    public let skipNullFields: Bool

    public init(indented!: Bool = false, escapeUnicode!: Bool = false, skipNullFields!: Bool = false) {
        this.indented = indented
        this.escapeUnicode = escapeUnicode
        this.skipNullFields = skipNullFields
    }
}

// JSON-RPC message serializer
public class JsonRpcSerializer {
    var config: SerializerConfig

    public init(config!: SerializerConfig = SerializerConfig()) {
        this.config = config
    }

    // Serialize a JSON-RPC message to string
    public func serialize(message: JsonRpcMessage): JsonRpcResult<String> {
        match (serializeToJsonValue(message)) {
            case JsonRpcResult.Success(jsonValue) => try {
                let jsonStr = if (config.indented) {
                    jsonValue.toString()
                } else {
                    jsonValue.toString()
                }
                JsonRpcResult.Success(jsonStr)
            } catch (e: Exception) {
                JsonRpcResult.ParseError("Failed to serialize JSON: ${e}")
            }
            case err => return JsonRpcResult.ParseError("Serialization failed")
        }
    }

    // Serialize a JSON-RPC message to JsonValue
    public func serializeToJsonValue(message: JsonRpcMessage): JsonRpcResult<JsonValue> {
        try {
            match (message) {
                case JsonRpcMessage.Request(req) => JsonRpcResult.Success(req.toJsonValue())
                case JsonRpcMessage.Response(resp) => JsonRpcResult.Success(resp.toJsonValue())
                case JsonRpcMessage.Notification(notif) => JsonRpcResult.Success(notif.toJsonValue())
            }
        } catch (e: Exception) {
            JsonRpcResult.ParseError("Serialization error: ${e}")
        }
    }

    // Serialize a batch of JSON-RPC messages
    public func serializeBatch(messages: ArrayList<JsonRpcMessage>): JsonRpcResult<String> {
        if (messages.size == 0) {
            return JsonRpcResult.ValidationError("Batch cannot be empty")
        }

        try {
            var jsonArray = JsonArray()

            for (message in messages) {
                match (serializeToJsonValue(message)) {
                    case JsonRpcResult.Success(jsonValue) => jsonArray.add(jsonValue)
                    case err => return JsonRpcResult.ParseError("Failed to serialize in batch")
                }
            }

            let jsonStr = if (config.indented) {
                jsonArray.toString()
            } else {
                jsonArray.toString()
            }

            JsonRpcResult.Success(jsonStr)
        } catch (e: Exception) {
            JsonRpcResult.ParseError("Failed to serialize batch: ${e}")
        }
    }

    // Serialize batch to JsonValue
    public func serializeBatchToJsonValue(messages: ArrayList<JsonRpcMessage>): JsonRpcResult<JsonValue> {
        if (messages.size == 0) {
            return JsonRpcResult.ValidationError("Batch cannot be empty")
        }

        try {
            var jsonArray = JsonArray()

            for (message in messages) {
                match (serializeToJsonValue(message)) {
                    case JsonRpcResult.Success(jsonValue) => jsonArray.add(jsonValue)
                    case err => return JsonRpcResult.ParseError("Failed to serialize batch to JsonValue")
                }
            }

            JsonRpcResult.Success(jsonArray)
        } catch (e: Exception) {
            JsonRpcResult.ParseError("Failed to serialize batch: ${e}")
        }
    }

    // Configuration methods
    public func setIndented(enabled: Bool): Unit {
        this.config = SerializerConfig(indented: enabled, escapeUnicode: config.escapeUnicode,
            skipNullFields: config.skipNullFields)
    }

    public func setEscapeUnicode(enabled: Bool): Unit {
        this.config = SerializerConfig(indented: config.indented, escapeUnicode: enabled,
            skipNullFields: config.skipNullFields)
    }

    public func setSkipNullFields(enabled: Bool): Unit {
        this.config = SerializerConfig(indented: config.indented, escapeUnicode: config.escapeUnicode,
            skipNullFields: enabled)
    }

    public func getConfig(): SerializerConfig {
        config
    }

    public func setConfig(newConfig: SerializerConfig): Unit {
        this.config = newConfig
    }
}

// Codec that combines parsing and serialization
public class JsonRpcCodec {
    let parser: JsonRpcParser
    let serializer: JsonRpcSerializer

    public init() {
        this.parser = JsonRpcParser()
        this.serializer = JsonRpcSerializer()
    }

    public init(parserConfig: ParserConfig, serializerConfig: SerializerConfig) {
        this.parser = JsonRpcParser(config: parserConfig)
        this.serializer = JsonRpcSerializer(config: serializerConfig)
    }

    // Parse string to message
    public func decode(jsonStr: String): JsonRpcResult<JsonRpcMessage> {
        parser.parse(jsonStr)
    }

    // Parse string to batch of messages
    public func decodeBatch(jsonStr: String): JsonRpcResult<ArrayList<JsonRpcMessage>> {
        parser.parseBatch(jsonStr)
    }

    // Serialize message to string
    public func encode(message: JsonRpcMessage): JsonRpcResult<String> {
        serializer.serialize(message)
    }

    // Serialize batch to string
    public func encodeBatch(messages: ArrayList<JsonRpcMessage>): JsonRpcResult<String> {
        serializer.serializeBatch(messages)
    }

    // Round-trip test: encode then decode should yield same message
    public func roundTripTest(message: JsonRpcMessage): JsonRpcResult<Bool> {
        match (encode(message)) {
            case JsonRpcResult.Success(encoded) => match (decode(encoded)) {
                case JsonRpcResult.Success(decoded) =>
                    // Compare the messages (this is a simplified comparison)
                    JsonRpcResult.Success(
                    encoded ==
                        decode(encoded)
                        .unwrapOr(JsonRpcMessage.Request(JsonRpcRequest(RequestId.NullId, "", None)))
                        .toString())
                case err => return JsonRpcResult.ParseError("Round-trip test failed")
            }
            case err => return JsonRpcResult.ParseError("Encoding failed")
        }
    }

    // Get parser instance
    public func getParser(): JsonRpcParser {
        parser
    }

    // Get serializer instance
    public func getSerializer(): JsonRpcSerializer {
        serializer
    }
}
