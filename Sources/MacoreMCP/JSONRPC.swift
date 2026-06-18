import Foundation

// MARK: - JSON-RPC 2.0 Types

/// A JSON-RPC 2.0 request message.
public struct JSONRPCRequest: Codable, Sendable {
    public let jsonrpc: String
    public let id: Int?
    public let method: String
    public let params: JSONValue?

    public init(id: Int? = nil, method: String, params: JSONValue? = nil) {
        self.jsonrpc = "2.0"
        self.id = id
        self.method = method
        self.params = params
    }
}

/// A JSON-RPC 2.0 response message.
public struct JSONRPCResponse: Codable, Sendable {
    public let jsonrpc: String
    public let id: Int?
    public let result: JSONValue?
    public let error: JSONRPCError?

    public init(id: Int?, result: JSONValue?, error: JSONRPCError? = nil) {
        self.jsonrpc = "2.0"
        self.id = id
        self.result = result
        self.error = error
    }
}

/// A JSON-RPC 2.0 error object.
public struct JSONRPCError: Codable, Sendable {
    public let code: Int
    public let message: String
    public let data: JSONValue?

    public init(code: Int, message: String, data: JSONValue? = nil) {
        self.code = code
        self.message = message
        self.data = data
    }

    // Standard error codes
    public static let parseError = JSONRPCError(code: -32700, message: "Parse error")
    public static let invalidRequest = JSONRPCError(code: -32600, message: "Invalid Request")
    public static let methodNotFound = JSONRPCError(code: -32601, message: "Method not found")
    public static let invalidParams = JSONRPCError(code: -32602, message: "Invalid params")
    public static let internalError = JSONRPCError(code: -32603, message: "Internal error")

    public static func serverError(_ message: String) -> JSONRPCError {
        JSONRPCError(code: -32000, message: message)
    }
}

// MARK: - Dynamic JSON Value

/// A type-erased JSON value that can represent any valid JSON.
public enum JSONValue: Codable, Sendable {
    case string(String)
    case number(Double)
    case integer(Int)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let v = try? container.decode(String.self) { self = .string(v) }
        else if let v = try? container.decode(Int.self) { self = .integer(v) }
        else if let v = try? container.decode(Double.self) { self = .number(v) }
        else if let v = try? container.decode(Bool.self) { self = .bool(v) }
        else if let v = try? container.decode([String: JSONValue].self) { self = .object(v) }
        else if let v = try? container.decode([JSONValue].self) { self = .array(v) }
        else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown JSON type") }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let v):  try container.encode(v)
        case .number(let v):  try container.encode(v)
        case .integer(let v): try container.encode(v)
        case .bool(let v):    try container.encode(v)
        case .object(let v):  try container.encode(v)
        case .array(let v):   try container.encode(v)
        case .null:           try container.encodeNil()
        }
    }
}

// MARK: - JSONValue Helpers

extension JSONValue {
    /// Wrap an Encodable value as a JSONValue by encoding and re-decoding.
    static func wrap<T: Encodable>(_ value: T) -> JSONValue? {
        guard let data = try? JSONEncoder().encode(JSONValueEncodableWrapper(value)),
              let decoded = try? JSONDecoder().decode(JSONValue.self, from: data)
        else { return nil }
        return decoded
    }

    /// Get an integer from the value if it's .integer.
    var integerValue: Int? {
        if case .integer(let i) = self { return i }; return nil
    }

    /// Get a string from the value if it's .string.
    var stringValue: String? {
        if case .string(let s) = self { return s }; return nil
    }

    /// Get a bool from the value if it's .bool.
    var boolValue: Bool? {
        if case .bool(let b) = self { return b }; return nil
    }

    /// Get a dict from the value if it's .object.
    var objectValue: [String: JSONValue]? {
        if case .object(let o) = self { return o }; return nil
    }

    /// String key lookup in an object value.
    subscript(_ key: String) -> JSONValue? {
        objectValue?[key]
    }
}

/// Helper to re-encode an Encodable value to JSON data.
private struct JSONValueEncodableWrapper: Encodable {
    let value: any Encodable
    init(_ value: any Encodable) { self.value = value }
    func encode(to encoder: Encoder) throws {
        try value.encode(to: encoder)
    }
}
