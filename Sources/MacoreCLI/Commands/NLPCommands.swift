import Foundation
import ArgumentParser
import MacoreFoundation
import MacoreCore
import MacoreServices

// MARK: - Embed Command

/// Generate sentence embedding vectors via NLEmbedding.
struct EmbedCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "embed",
        abstract: "Generate a sentence embedding vector from text using on-device NLEmbedding."
    )

    @Argument(help: "Text to embed")
    var text: String

    @Option(name: .long, help: "Model revision")
    var revision: Int?

    func run() async throws {
        let registry = makeNLPHandlers()
        let result = try await registry.embedding.handle(
            EmbeddingRequest(text: text, revision: revision)
        )
        outputCommandResult(result)
    }
}

// MARK: - Tokenize Command

/// Tokenize text into words, sentences, or paragraphs.
struct TokenizeCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "tokenize",
        abstract: "Tokenize text into words/sentences/paragraphs using NLTokenizer."
    )

    @Argument(help: "Text to tokenize")
    var text: String

    @Option(name: .long, help: "Token unit: word, sentence, paragraph, document")
    var unit: String = "word"

    func run() async throws {
        let tokenUnit: TokenUnit = switch unit.lowercased() {
        case "sentence":  .sentence
        case "paragraph": .paragraph
        case "document":  .document
        default:          .word
        }

        let handler = NLPHandler(tokenizerService: NLTokenizerService())
        let result = try handler.tokenize(TokenizeRequest(text: text, unit: tokenUnit))
        outputCommandResult(CommandResult.success(result))
    }
}

// MARK: - Language Detect Command

/// Detect the language of input text.
struct LangCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "lang",
        abstract: "Detect the language of input text using NLLanguageRecognizer."
    )

    @Argument(help: "Text to analyze")
    var text: String

    func run() async throws {
        let handler = NLPHandler(tokenizerService: NLTokenizerService())
        let result = try handler.detectLanguage(LanguageDetectRequest(text: text))
        outputCommandResult(CommandResult.success(result))
    }
}

// MARK: - NER Command

/// Named Entity Recognition — extract people, places, organizations from text.
struct NERCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "ner",
        abstract: "Extract named entities (people, places, organizations) from text using NLTagger."
    )

    @Argument(help: "Text to analyze")
    var text: String

    func run() async throws {
        let handler = NLPHandler(tokenizerService: NLTokenizerService())
        let result = try handler.extractEntities(NERRequest(text: text))
        outputCommandResult(CommandResult.success(result))
    }
}

// MARK: - RAG Command

/// Local RAG: index documents, perform semantic search, and cluster text.
struct RAGCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "rag",
        abstract: "Index documents and perform semantic search (local RAG).",
        subcommands: [RAGIndexCommand.self, RAGSearchCommand.self, RAGClusterCommand.self]
    )
}

struct RAGIndexCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "index",
        abstract: "Index documents from a directory for semantic search."
    )

    @Argument(help: "Path to directory or file to index")
    var path: String

    @Option(name: .long, help: "Optional ID prefix for namespacing")
    var prefix: String?

    func run() async throws {
        let registry = makeNLPHandlers()
        let result = try await registry.rag.index(
            RAGIndexRequest(path: path, idPrefix: prefix)
        )
        outputCommandResult(result)
    }
}

struct RAGSearchCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "search",
        abstract: "Search indexed documents using semantic similarity."
    )

    @Argument(help: "Search query")
    var query: String

    @Option(name: .shortAndLong, help: "Number of results to return")
    var topK: Int = 5

    func run() async throws {
        let registry = makeNLPHandlers()
        let result = try await registry.rag.search(
            RAGSearchRequest(query: query, topK: topK)
        )
        outputCommandResult(result)
    }
}

/// Cluster text by semantic similarity — deduplicate logs, error messages, etc.
struct RAGClusterCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "cluster",
        abstract: "Cluster text lines by semantic similarity (dedup logs, errors, etc.)."
    )

    @Argument(help: "Path to text file (use '-' for stdin)")
    var filePath: String

    @Option(name: .shortAndLong, help: "Similarity threshold (0.0–1.0)")
    var threshold: Float = 0.85

    func run() async throws {
        // Read text from file or stdin
        let text: String
        if filePath == "-" {
            let stdinData = FileHandle.standardInput.readDataToEndOfFile()
            guard let str = String(data: stdinData, encoding: .utf8) else {
                throw MacoreError.invalidInput("Cannot read UTF-8 text from stdin.")
            }
            text = str
        } else {
            text = try String(contentsOfFile: filePath, encoding: .utf8)
        }

        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        guard !lines.isEmpty else {
            throw MacoreError.invalidInput("No non-empty lines found in input.")
        }

        let embedService = NLEmbeddingService()
        let clusterer = ContextClusterer(embeddingService: embedService)
        let result = try await clusterer.cluster(lines, threshold: threshold)
        outputCommandResult(CommandResult.success(result))
    }
}

// MARK: - DI Registry

private struct NLPHandlers {
    let embedding: EmbeddingHandler
    let rag: RAGHandler
}

private func makeNLPHandlers() -> NLPHandlers {
    let container = ServiceContainer()

    let embedToken = container.register(EmbeddingServiceProtocol.self) { _ in
        NLEmbeddingService()
    }

    // Resolve dependencies outside register closures to avoid NSLock deadlock.
    let embeddingService = container.resolve(embedToken)

    let retrieverToken = container.register(Retriever.self) { _ in
        LocalRetriever(embeddingService: embeddingService)
    }

    let embedHdlToken = container.register(EmbeddingHandler.self) { _ in
        EmbeddingHandler(embeddingService: embeddingService)
    }

    let retriever = container.resolve(retrieverToken)
    let ragHdlToken = container.register(RAGHandler.self) { _ in
        RAGHandler(retriever: retriever)
    }

    return NLPHandlers(
        embedding: container.resolve(embedHdlToken),
        rag: container.resolve(ragHdlToken)
    )
}
