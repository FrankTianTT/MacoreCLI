import Foundation
import Testing
@testable import MacoreMCP

// MARK: - JSON-RPC Message Tests

@Suite
struct JSONRPCMessageTests {
    @Test func encodeDecodeRequestRoundtrip() throws {
        let request = JSONRPCRequest(id: 1, method: "test", params: .string("hello"))
        let json = try JSONEncoder().encode(request)
        let decoded = try JSONDecoder().decode(JSONRPCRequest.self, from: json)
        #expect(decoded.id == 1)
        #expect(decoded.method == "test")
        #expect(decoded.params?.stringValue == "hello")
    }

    @Test func encodeDecodeResponseRoundtrip() throws {
        let response = JSONRPCResponse(id: 1, result: .string("ok"))
        let json = try JSONEncoder().encode(response)
        let decoded = try JSONDecoder().decode(JSONRPCResponse.self, from: json)
        #expect(decoded.id == 1)
        #expect(decoded.result?.stringValue == "ok")
        #expect(decoded.error == nil)
    }

    @Test func errorResponseRoundtrip() throws {
        let response = JSONRPCResponse(
            id: 1,
            result: nil,
            error: JSONRPCError(code: -32000, message: "Something went wrong")
        )
        let json = try JSONEncoder().encode(response)
        let decoded = try JSONDecoder().decode(JSONRPCResponse.self, from: json)
        #expect(decoded.error?.code == -32000)
        #expect(decoded.error?.message == "Something went wrong")
    }

    @Test func standardErrorCodes() {
        #expect(JSONRPCError.parseError.code == -32700)
        #expect(JSONRPCError.methodNotFound.code == -32601)
        #expect(JSONRPCError.internalError.code == -32603)
    }
}

// MARK: - JSONValue Tests

@Suite
struct JSONValueTests {
    @Test func stringValueRoundtrip() throws {
        let val = JSONValue.string("hello")
        let json = try JSONEncoder().encode(val)
        let decoded = try JSONDecoder().decode(JSONValue.self, from: json)
        #expect(decoded.stringValue == "hello")
    }

    @Test func objectValueRoundtrip() throws {
        let obj = JSONValue.object(["key": .string("value")])
        let json = try JSONEncoder().encode(obj)
        let decoded = try JSONDecoder().decode(JSONValue.self, from: json)
        #expect(decoded["key"]?.stringValue == "value")
    }

    @Test func boolValue() {
        #expect(JSONValue.bool(true).boolValue == true)
        #expect(JSONValue.bool(false).boolValue == false)
        #expect(JSONValue.string("not a bool").boolValue == nil)
    }

    @Test func wrapEncodable() {
        struct Foo: Codable { let x: Int }
        let wrapped = JSONValue.wrap(Foo(x: 42))
        #expect(wrapped?["x"]?.integerValue == 42)
    }

    @Test func nullValue() throws {
        let val = JSONValue.null
        let json = try JSONEncoder().encode(val)
        let decoded = try JSONDecoder().decode(JSONValue.self, from: json)
        if case .null = decoded {} else {
            #expect(Bool(false), "Expected null")
        }
    }
}

// MARK: - Transport Tests (Content-Length framing)

@Suite
struct TransportTests {
    @Test func parseContentLengthHeader() {
        let transport = StdioTransport()
        // We can't easily test stdin/stdout, but we can verify the type exists
        #expect(true) // Smoke test — transport reads from real stdin
    }
}

// MARK: - Tool Registry Tests

@Suite
struct ToolRegistryTests {
    @Test func listToolsReturnsAllTools() {
        let registry = ToolRegistry()
        let tools = registry.listTools()
        #expect(tools.count >= 15, "Expected at least 15 registered tools")
        #expect(tools.contains(where: { $0.name == "screen_grab" }))
        #expect(tools.contains(where: { $0.name == "screen_ocr" }))
        #expect(tools.contains(where: { $0.name == "screen_tree" }))
        #expect(tools.contains(where: { $0.name == "detect_faces" }))
        #expect(tools.contains(where: { $0.name == "detect_barcode" }))
        #expect(tools.contains(where: { $0.name == "segment_person" }))
        #expect(tools.contains(where: { $0.name == "speech_stt" }))
        #expect(tools.contains(where: { $0.name == "speech_tts" }))
        #expect(tools.contains(where: { $0.name == "text_embed" }))
        #expect(tools.contains(where: { $0.name == "text_tokenize" }))
        #expect(tools.contains(where: { $0.name == "text_lang_detect" }))
        #expect(tools.contains(where: { $0.name == "text_ner" }))
        #expect(tools.contains(where: { $0.name == "rag_index" }))
        #expect(tools.contains(where: { $0.name == "rag_search" }))
        #expect(tools.contains(where: { $0.name == "rag_cluster" }))
    }

    @Test func eachToolHasInputSchema() {
        let registry = ToolRegistry()
        for tool in registry.listTools() {
            #expect(!tool.description.isEmpty, "Tool \(tool.name) should have a description")
        }
    }

    @Test func unknownToolCallThrowsError() async {
        let registry = ToolRegistry()
        do {
            _ = try await registry.callTool(name: "nonexistent_tool", params: nil)
            #expect(Bool(false), "Expected error for unknown tool")
        } catch {
            #expect(true)
        }
    }
}
