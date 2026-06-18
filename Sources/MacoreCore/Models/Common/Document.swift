import Foundation

public struct Document: Codable, Sendable {
    public let id: String
    public let content: String
    public let metadata: [String: String]

    public init(id: String, content: String, metadata: [String: String] = [:]) {
        self.id = id
        self.content = content
        self.metadata = metadata
    }
}
