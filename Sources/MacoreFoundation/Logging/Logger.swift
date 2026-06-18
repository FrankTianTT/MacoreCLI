import Foundation

/// Structured JSON logger. All log output goes to stderr to keep stdout clean
/// for JSON-RPC (MCP) and Unix pipe data.
public final class Logger: Sendable {
    public enum Level: String, Codable, Sendable {
        case debug
        case info
        case warning
        case error
    }

    private let level: Level
    private let encoder = JSONEncoder()

    public init(level: Level = .info) {
        self.level = level
    }

    /// Log a message at the given level. Message is silently dropped if below the configured level.
    public func log(_ level: Level, _ message: String, metadata: [String: String] = [:]) {
        guard level >= self.level else { return }

        let entry: [String: AnyCodable] = [
            "level": AnyCodable(level.rawValue),
            "timestamp": AnyCodable(ISO8601DateFormatter().string(from: Date())),
            "message": AnyCodable(message),
            "metadata": AnyCodable(metadata),
        ]

        if let data = try? encoder.encode(entry) {
            let line = String(data: data, encoding: .utf8) ?? message
            FileHandle.standardError.write(Data("\(line)\n".utf8))
        }
    }

    public func debug(_ message: String, metadata: [String: String] = [:]) {
        log(.debug, message, metadata: metadata)
    }

    public func info(_ message: String, metadata: [String: String] = [:]) {
        log(.info, message, metadata: metadata)
    }

    public func warning(_ message: String, metadata: [String: String] = [:]) {
        log(.warning, message, metadata: metadata)
    }

    public func error(_ message: String, metadata: [String: String] = [:]) {
        log(.error, message, metadata: metadata)
    }
}

/// JSON-encodable wrapper for heterogeneous dictionary values.
struct AnyCodable: Encodable {
    let value: Any
    init(_ value: Any) { self.value = value }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let v as String:  try container.encode(v)
        case let v as Int:     try container.encode(v)
        case let v as Double:  try container.encode(v)
        case let v as Bool:    try container.encode(v)
        case let v as [String: String]: try container.encode(v)
        case let v as Encodable:
            // Wrap in a type-erased encoder
            try v.encode(to: encoder)
        default:
            try container.encode(String(describing: value))
        }
    }
}

// MARK: - Comparable for Level

extension Logger.Level: Comparable {
    private var sortOrder: Int {
        switch self {
        case .debug:   return 0
        case .info:    return 1
        case .warning: return 2
        case .error:   return 3
        }
    }

    public static func < (lhs: Logger.Level, rhs: Logger.Level) -> Bool {
        lhs.sortOrder < rhs.sortOrder
    }
}
