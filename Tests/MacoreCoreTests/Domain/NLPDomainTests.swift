import Foundation
import Testing
@testable import MacoreCore
import MacoreFoundation

// MARK: - Mock Embedding Service

/// Mock embedding service that returns simple 3D vectors for testing.
private final class MockEmbeddingService: EmbeddingServiceProtocol, @unchecked Sendable {
    func warmUp() async throws {}
    func healthCheck() async -> Bool { true }
    func shutdown() async {}

    func embed(_ text: String, revision: Int?) async throws -> CommandResult<EmbeddingResult> {
        // Deterministic 3D embedding based on text hash.
        let hash = abs(text.hashValue)
        let x = Float(hash % 100) / 100.0
        let y = Float((hash / 100) % 100) / 100.0
        let z = Float((hash / 10000) % 100) / 100.0
        let norm = sqrt(x * x + y * y + z * z)
        let vector = norm > 0 ? [x / norm, y / norm, z / norm] : [1.0, 0.0, 0.0]

        let metadata = ExecutionMetadata(
            durationMs: 1,
            frameworkVersion: "Mock",
            hardwareAcceleration: .cpu
        )

        return CommandResult.success(
            EmbeddingResult(vector: vector, dimension: 3, revision: revision, modelName: "Mock"),
            metadata: metadata
        )
    }

}

// MARK: - Cosine Similarity Tests

@Suite
struct CosineSimilarityTests {
    @Test func identicalVectorsReturnOne() {
        let v: [Float] = [1, 2, 3]
        #expect(abs(CosineSimilarity.compute(v, v) - 1.0) < 0.0001)
    }

    @Test func orthogonalVectorsReturnZero() {
        #expect(CosineSimilarity.compute([1, 0], [0, 1]) == 0.0)
    }

    @Test func oppositeVectorsReturnNegativeOne() {
        #expect(CosineSimilarity.compute([1, 0], [-1, 0]) == -1.0)
    }

    @Test func emptyVectorsReturnZero() {
        #expect(CosineSimilarity.compute([], []) == 0.0)
    }

    @Test func mismatchedLengthsReturnZero() {
        #expect(CosineSimilarity.compute([1, 2], [1, 2, 3]) == 0.0)
    }

    @Test func knownSimilarity() {
        // cos(45°) ≈ 0.707
        let sim = CosineSimilarity.compute([1, 0], [1, 1])
        #expect(abs(sim - 0.7071) < 0.01)
    }
}

// MARK: - Local Retriever Tests

@Suite
struct LocalRetrieverTests {
    @Test func emptyRetrieverReturnsNoResults() async throws {
        let mock = MockEmbeddingService()
        let retriever = LocalRetriever(embeddingService: mock)

        let count = await retriever.count()
        #expect(count == 0)

        let results = try await retriever.search(query: "test", topK: 5)
        #expect(results.isEmpty)
    }

    @Test func indexAndSearchReturnsResults() async throws {
        let mock = MockEmbeddingService()
        let retriever = LocalRetriever(embeddingService: mock)

        let docs = [
            Document(id: "1", content: "Swift is a programming language"),
            Document(id: "2", content: "Python is great for data science"),
            Document(id: "3", content: "SwiftUI makes iOS apps easy"),
        ]

        try await retriever.index(docs)

        let count = await retriever.count()
        #expect(count == 3)

        let results = try await retriever.search(query: "Swift programming", topK: 2)
        #expect(results.count == 2)
        // Results should be sorted by score descending.
        #expect(results[0].score >= results[1].score)
        // All returned results should have valid document IDs.
        #expect(results.allSatisfy { $0.documentId.isEmpty == false })
    }

    @Test func clearRemovesAllDocuments() async throws {
        let mock = MockEmbeddingService()
        let retriever = LocalRetriever(embeddingService: mock)

        try await retriever.index([Document(id: "1", content: "test")])
        var count = await retriever.count()
        #expect(count == 1)

        await retriever.clear()
        count = await retriever.count()
        #expect(count == 0)
    }
}

// MARK: - Context Clusterer Tests

@Suite
struct ContextClustererTests {
    @Test func emptyInputReturnsEmptyClusters() async throws {
        let mock = MockEmbeddingService()
        let clusterer = ContextClusterer(embeddingService: mock)

        let result = try await clusterer.cluster([], threshold: 0.85)
        #expect(result.totalCount == 0)
        #expect(result.clusterCount == 0)
    }

    @Test func singleTextReturnsSingleCluster() async throws {
        let mock = MockEmbeddingService()
        let clusterer = ContextClusterer(embeddingService: mock)

        let result = try await clusterer.cluster(["Hello world"])
        #expect(result.totalCount == 1)
        #expect(result.clusterCount == 1)
        #expect(result.clusters[0].cohesion == 1.0)
        #expect(result.clusters[0].representative == "Hello world")
    }

    @Test func identicalTextsClusterTogether() async throws {
        let mock = MockEmbeddingService()
        let clusterer = ContextClusterer(embeddingService: mock)

        // With our deterministic mock, identical text → identical vector → cohesion ≈ 1.0
        let texts = ["Swift programming", "Swift programming", "Swift programming"]
        let result = try await clusterer.cluster(texts, threshold: 0.999)

        #expect(result.clusterCount == 1)
        #expect(result.clusters[0].memberIndices.count == 3)
        #expect(abs(result.clusters[0].cohesion - 1.0) < 0.0001)
    }

    @Test func dissimilarTextsFormSeparateClusters() async throws {
        let mock = MockEmbeddingService()
        let clusterer = ContextClusterer(embeddingService: mock)

        // These should have very different vectors due to different hash inputs
        let texts = [
            "AAAA",
            "BBBB",
            "CCCC",
        ]
        let result = try await clusterer.cluster(texts, threshold: 0.999)

        // With very high threshold and different text, each should be its own cluster
        #expect(result.clusterCount == 3)
    }
}
