import Foundation
import MacoreFoundation

/// Result of context clustering.
public struct ClusterResult: Codable, Sendable {
    /// Groups of text indices that belong together.
    public let clusters: [Cluster]
    /// Total number of input texts.
    public let totalCount: Int
    /// Number of clusters found.
    public let clusterCount: Int

    public init(clusters: [Cluster], totalCount: Int) {
        self.clusters = clusters
        self.totalCount = totalCount
        self.clusterCount = clusters.count
    }
}

/// A single cluster of semantically similar texts.
public struct Cluster: Codable, Sendable {
    /// Indices into the original text array.
    public let memberIndices: [Int]
    /// Average pairwise similarity within this cluster.
    public let cohesion: Float
    /// Representative text (the one closest to the cluster centroid).
    public let representative: String

    public init(memberIndices: [Int], cohesion: Float, representative: String) {
        self.memberIndices = memberIndices
        self.cohesion = cohesion
        self.representative = representative
    }
}

/// Clusters text chunks by semantic similarity using embeddings.
///
/// Useful for deduplicating log lines, error messages, or any repetitive text
/// before sending to a cloud LLM — reducing context window waste.
///
/// Dependencies: `any EmbeddingServiceProtocol` (injected).
public struct ContextClusterer: Sendable {
    private let embeddingService: any EmbeddingServiceProtocol

    public init(embeddingService: any EmbeddingServiceProtocol) {
        self.embeddingService = embeddingService
    }

    /// Cluster texts by similarity. Each text is embedded, then pairwise
    /// cosine similarity is computed. Texts with similarity >= threshold
    /// are grouped into the same cluster.
    ///
    /// - Parameters:
    ///   - texts: Input texts to cluster.
    ///   - threshold: Minimum cosine similarity to group texts (0.0–1.0, default 0.85).
    /// - Returns: `ClusterResult` with groups and cohesion scores.
    public func cluster(
        _ texts: [String],
        threshold: Float = 0.85
    ) async throws -> ClusterResult {
        guard !texts.isEmpty else {
            return ClusterResult(clusters: [], totalCount: 0)
        }

        // Embed all texts
        var embeddings: [[Float]] = []
        for text in texts {
            let result = try await embeddingService.embed(text, revision: nil)
            guard let vector = result.data?.vector else {
                throw MacoreError.frameworkError("Failed to embed text for clustering.")
            }
            embeddings.append(vector)
        }

        // Greedy clustering: assign each text to the first cluster it matches
        var clusters: [[Int]] = []
        var assigned: Set<Int> = []

        for i in 0..<texts.count {
            guard !assigned.contains(i) else { continue }

            var cluster: [Int] = [i]
            for j in (i + 1)..<texts.count {
                guard !assigned.contains(j) else { continue }
                let sim = CosineSimilarity.compute(embeddings[i], embeddings[j])
                if sim >= threshold {
                    cluster.append(j)
                    assigned.insert(j)
                }
            }
            assigned.insert(i)
            clusters.append(cluster)
        }

        // Build result clusters with cohesion and representative
        let resultClusters: [Cluster] = clusters.map { members in
            let cohesion = computeCohesion(members: members, embeddings: embeddings)
            let rep = findRepresentative(members: members, embeddings: embeddings, texts: texts)
            return Cluster(memberIndices: members, cohesion: cohesion, representative: rep)
        }

        return ClusterResult(clusters: resultClusters, totalCount: texts.count)
    }

    // MARK: - Private helpers

    /// Average pairwise cosine similarity within a cluster.
    private func computeCohesion(members: [Int], embeddings: [[Float]]) -> Float {
        guard members.count > 1 else { return 1.0 }
        var total: Float = 0.0
        var count = 0
        for i in 0..<members.count {
            for j in (i + 1)..<members.count {
                total += CosineSimilarity.compute(embeddings[members[i]], embeddings[members[j]])
                count += 1
            }
        }
        return count > 0 ? total / Float(count) : 1.0
    }

    /// Find the member closest to the cluster centroid (average embedding).
    private func findRepresentative(
        members: [Int],
        embeddings: [[Float]],
        texts: [String]
    ) -> String {
        guard let first = members.first else { return "" }
        guard members.count > 1, let dim = embeddings.first?.count, dim > 0 else {
            return texts[first]
        }

        // Compute centroid
        var centroid = [Float](repeating: 0, count: dim)
        for idx in members {
            let emb = embeddings[idx]
            for d in 0..<dim {
                centroid[d] += emb[d]
            }
        }
        let n = Float(members.count)
        for d in 0..<dim {
            centroid[d] /= n
        }

        // Find member closest to centroid
        var bestIdx = first
        var bestSim: Float = -1
        for idx in members {
            let sim = CosineSimilarity.compute(embeddings[idx], centroid)
            if sim > bestSim {
                bestSim = sim
                bestIdx = idx
            }
        }
        return texts[bestIdx]
    }
}
