import Foundation

/// Strategy protocol for formatting command results.
public protocol OutputFormatter: Sendable {
    func format<T: Codable>(_ value: T) throws -> String
    var contentType: String { get }
}

// MARK: - JSON Output Formatter

public struct JSONOutputFormatter: OutputFormatter {
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    public var contentType: String { "application/json" }

    public init() {}

    public func format<T: Codable>(_ value: T) throws -> String {
        let data = try encoder.encode(value)
        return String(data: data, encoding: .utf8)!
    }
}

// MARK: - Shared CLI Output Helpers

/// Format and print a CommandResult as JSON to stdout.
public func outputCommandResult<T: Codable & Sendable>(_ result: CommandResult<T>) {
    let formatter = JSONOutputFormatter()
    if let json = try? formatter.format(result) {
        print(json)
    }
}

