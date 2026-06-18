import Foundation
import MacoreFoundation

/// In-memory vector store with cosine similarity search.
///
/// Implements `Retriever` for local RAG. Stores document embeddings
/// as `[Float]` arrays and performs exact nearest-neighbor search via cosine similarity.
///
/// Uses `any EmbeddingServiceProtocol` (dependency inversion) — the actual
/// embedding model is injected, keeping this domain logic testable without
/// real Apple framework calls.
public struct LocalRetriever: Retriever, Sendable {
    private let embeddingService: any EmbeddingServiceProtocol

    /// Thread-safe storage via actor.
    private let vectorStore = VectorStore()

    public init(embeddingService: any EmbeddingServiceProtocol) {
        self.embeddingService = embeddingService
    }

    // MARK: - Retriever

    public func index(_ documents: [Document]) async throws {
        for doc in documents {
            let result = try await embeddingService.embed(doc.content, revision: nil)
            guard let vector = result.data?.vector else {
                throw MacoreError.frameworkError("Failed to embed document: \(doc.id)")
            }
            await vectorStore.insert(id: doc.id, vector: vector, document: doc)
        }
    }

    public func search(query: String, topK: Int) async throws -> [RetrievalResult] {
        let result = try await embeddingService.embed(query, revision: nil)
        guard let queryVector = result.data?.vector else {
            throw MacoreError.frameworkError("Failed to embed query.")
        }
        return await vectorStore.search(query: queryVector, topK: topK)
    }

    /// Number of indexed documents.
    public func count() async -> Int {
        await vectorStore.count
    }

    /// Remove all indexed documents.
    public func clear() async {
        await vectorStore.clear()
    }
}

// MARK: - Vector Store Actor

/// Thread-safe in-memory vector storage.
private actor VectorStore {
    private var vectors: [String: [Float]] = [:]
    private var documents: [String: Document] = [:]

    var count: Int { vectors.count }

    func insert(id: String, vector: [Float], document: Document) {
        vectors[id] = vector
        documents[id] = document
    }

    func search(query: [Float], topK: Int) -> [RetrievalResult] {
        guard !vectors.isEmpty else { return [] }

        var scored: [(id: String, score: Float)] = []
        for (id, vec) in vectors {
            let score = CosineSimilarity.compute(query, vec)
            scored.append((id, score))
        }

        scored.sort { $0.score > $1.score }
        let top = scored.prefix(topK)

        return top.compactMap { item in
            guard let doc = documents[item.id] else { return nil }
            return RetrievalResult(
                documentId: item.id,
                content: doc.content,
                score: item.score,
                metadata: doc.metadata
            )
        }
    }

    func clear() {
        vectors.removeAll()
        documents.removeAll()
    }
}

// MARK: - Cosine Similarity (Pure Swift)

/// Pure-Swift cosine similarity computation. No Accelerate dependency needed
/// at the domain layer — the adapter layer can optionally provide an optimized
/// implementation via `EmbeddingServiceProtocol.similarity`.
public enum CosineSimilarity {
    /// Compute cosine similarity between two equal-length vectors.
    /// Returns 1.0 for identical, -1.0 for opposite, 0.0 for orthogonal.
    /// Returns 0.0 if either vector is empty or lengths differ.
    public static func compute(_ a: [Float], _ b: [Float]) -> Float {
        guard a.count == b.count, !a.isEmpty else { return 0.0 }

        var dotProduct: Float = 0.0
        var normA: Float = 0.0
        var normB: Float = 0.0

        for i in 0..<a.count {
            dotProduct += a[i] * b[i]
            normA += a[i] * a[i]
            normB += b[i] * b[i]
        }

        let denominator = sqrt(normA) * sqrt(normB)
        guard denominator > 0 else { return 0.0 }
        return dotProduct / denominator
    }
}
