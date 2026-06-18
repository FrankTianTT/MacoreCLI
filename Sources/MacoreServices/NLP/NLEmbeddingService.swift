import Foundation
import NaturalLanguage
import MacoreFoundation
import MacoreCore

public final class NLEmbeddingService: EmbeddingServiceProtocol, @unchecked Sendable {

    public init() {}

    // MARK: - ServiceLifecycle

    public func warmUp() async throws {
        _ = NLEmbedding.sentenceEmbedding(for: .english)
    }

    public func healthCheck() async -> Bool {
        NLEmbedding.sentenceEmbedding(for: .english) != nil
    }


    // MARK: - EmbeddingServiceProtocol

    public func embed(
        _ text: String,
        revision: Int?
    ) async throws -> CommandResult<EmbeddingResult> {
        let start = ContinuousClock.Instant.now

        guard !text.isEmpty else {
            throw MacoreError.invalidInput("Text to embed must not be empty.")
        }

        let language = detectLanguage(for: text)
        guard let embedding = NLEmbedding.sentenceEmbedding(for: language) else {
            throw MacoreError.unsupported("Sentence embedding not available for language: \(language)")
        }

        guard let doubleVector = embedding.vector(for: text) else {
            throw MacoreError.frameworkError("Failed to generate embedding vector for text.")
        }

        let vector = doubleVector.map { Float($0) }
        let dim = embedding.dimension

        let metadata = ExecutionMetadata.naturalLanguage(start: start)

        let result = EmbeddingResult(
            vector: vector,
            dimension: dim,
            revision: revision ?? embedding.revision,
            modelName: "NLEmbedding.sentenceEmbedding"
        )

        return CommandResult.success(result, metadata: metadata)
    }

    // MARK: - Private

    /// Map detected language to NLLanguage for embedding model selection.
    private func detectLanguage(for text: String) -> NLLanguage {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        // Default to English if detection fails or confidence is too low.
        guard let lang = recognizer.dominantLanguage,
              recognizer.languageHypotheses(withMaximum: 1)[lang] ?? 0 > 0.3
        else {
            return .english
        }
        return lang
    }
}
