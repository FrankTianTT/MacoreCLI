import Foundation
import MacoreFoundation

/// Request to index documents from a directory for semantic search.
public struct RAGIndexRequest: Codable, Sendable {
    /// Path to a directory or file to index.
    public let path: String
    /// Optional prefix for document IDs (namespacing).
    public let idPrefix: String?

    public init(path: String, idPrefix: String? = nil) {
        self.path = path
        self.idPrefix = idPrefix
    }
}

/// Request to search indexed documents by semantic similarity.
public struct RAGSearchRequest: Codable, Sendable {
    /// The search query.
    public let query: String
    /// Number of top results to return.
    public let topK: Int

    public init(query: String, topK: Int = 5) {
        self.query = query
        self.topK = topK
    }
}

/// Handler for local RAG: document indexing and semantic search.
///
/// Uses an injected `Retriever` to manage the in-memory vector index.
/// Note: The vector index is in-memory and lost when the process exits.
public struct RAGHandler: Sendable {
    private let retriever: any Retriever

    public init(retriever: any Retriever) {
        self.retriever = retriever
    }

    /// Index text documents from a directory or file path.
    /// - Parameter request: Path to index and optional ID prefix.
    /// - Returns: `CommandResult<IndexSummary>` with count of indexed documents.
    /// - Throws: `MacoreError.invalidInput` if no readable documents are found.
    public func index(_ request: RAGIndexRequest) async throws -> CommandResult<IndexSummary> {
        let url = URL(fileURLWithPath: request.path)
        let documents = try loadDocuments(from: url, idPrefix: request.idPrefix ?? "")

        guard !documents.isEmpty else {
            throw MacoreError.invalidInput("No readable documents found at: \(request.path)")
        }

        try await retriever.index(documents)

        let summary = IndexSummary(
            documentsIndexed: documents.count,
            sourcePath: request.path
        )

        let metadata = ExecutionMetadata(
            durationMs: 0,
            frameworkVersion: "MacoreCore",
            hardwareAcceleration: .cpu
        )

        return CommandResult.success(summary, metadata: metadata)
    }

    /// Search indexed documents by semantic similarity.
    /// - Parameter request: Query string and number of results.
    /// - Returns: `CommandResult<[RetrievalResult]>` ranked by relevance.
    /// - Throws: `MacoreError.invalidInput` if query is empty.
    public func search(_ request: RAGSearchRequest) async throws -> CommandResult<[RetrievalResult]> {
        guard !request.query.isEmpty else {
            throw MacoreError.invalidInput("Search query must not be empty.")
        }
        let results = try await retriever.search(query: request.query, topK: request.topK)

        let metadata = ExecutionMetadata(
            durationMs: 0,
            frameworkVersion: "MacoreCore",
            hardwareAcceleration: .cpu
        )

        return CommandResult.success(results, metadata: metadata)
    }

    private func loadDocuments(from url: URL, idPrefix: String) throws -> [Document] {
        let fm = FileManager.default
        var docs: [Document] = []

        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else {
            throw MacoreError.invalidInput("Path does not exist: \(url.path)")
        }

        let fileURLs: [URL]
        if isDir.boolValue {
            let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: nil)
            fileURLs = enumerator?.allObjects.compactMap { $0 as? URL } ?? []
        } else {
            fileURLs = [url]
        }

        for fileURL in fileURLs {
            // Only process text-like files
            let ext = fileURL.pathExtension.lowercased()
            guard ["txt", "md", "swift", "json", "xml", "csv", "log", "yaml", "yml", "html", "py", "js", "ts", "sh"].contains(ext) else {
                continue
            }

            guard let content = try? String(contentsOf: fileURL, encoding: .utf8) else { continue }
            guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }

            let docId = idPrefix.isEmpty ? fileURL.path : "\(idPrefix)/\(fileURL.path)"
            docs.append(Document(id: docId, content: content, metadata: [
                "filename": fileURL.lastPathComponent,
                "extension": ext,
            ]))
        }

        return docs
    }
}

/// Summary result after indexing.
public struct IndexSummary: Codable, Sendable {
    public let documentsIndexed: Int
    public let sourcePath: String

    public init(documentsIndexed: Int, sourcePath: String) {
        self.documentsIndexed = documentsIndexed
        self.sourcePath = sourcePath
    }
}
