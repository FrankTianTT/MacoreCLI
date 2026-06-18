import Foundation
import MacoreFoundation

/// Request to generate a sentence embedding vector from text.
public struct EmbeddingRequest: Codable, Sendable {
    /// The text to embed.
    public let text: String
    /// Optional NLEmbedding model revision (nil = default).
    public let revision: Int?

    public init(text: String, revision: Int? = nil) {
        self.text = text
        self.revision = revision
    }
}

/// Handler for text embedding using on-device Natural Language models.
///
/// Validates input and delegates to the injected `EmbeddingServiceProtocol`.
public struct EmbeddingHandler: CommandHandler, Sendable {
    private let embeddingService: any EmbeddingServiceProtocol

    public init(embeddingService: any EmbeddingServiceProtocol) {
        self.embeddingService = embeddingService
    }

    /// Generate an embedding vector for the given text.
    /// - Parameter request: The text and optional model revision.
    /// - Returns: `CommandResult<EmbeddingResult>` with the embedding vector.
    /// - Throws: `MacoreError.invalidInput` if text is empty.
    public func handle(_ request: EmbeddingRequest) async throws -> CommandResult<EmbeddingResult> {
        guard !request.text.isEmpty else {
            throw MacoreError.invalidInput("Text to embed must not be empty.")
        }
        return try await embeddingService.embed(request.text, revision: request.revision)
    }
}
