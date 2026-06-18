import Foundation

public struct TokenizeResult: Codable, Sendable {
    public let tokens: [TokenInfo]
    public let unit: TokenUnit
    public let language: String?

    public init(tokens: [TokenInfo], unit: TokenUnit, language: String? = nil) {
        self.tokens = tokens
        self.unit = unit
        self.language = language
    }
}

public struct TokenInfo: Codable, Sendable {
    public let text: String
    public let start: Int
    public let end: Int
    public let tag: String?

    public init(text: String, start: Int, end: Int, tag: String? = nil) {
        self.text = text
        self.start = start
        self.end = end
        self.tag = tag
    }
}

public enum TokenUnit: String, Codable, Sendable {
    case word
    case sentence
    case paragraph
    case document
}

public struct LanguageDetectResult: Codable, Sendable {
    public let languageCode: String
    public let confidence: Float
    public let hypotheses: [LanguageHypothesis]

    public init(
        languageCode: String,
        confidence: Float,
        hypotheses: [LanguageHypothesis] = []
    ) {
        self.languageCode = languageCode
        self.confidence = confidence
        self.hypotheses = hypotheses
    }
}

public struct LanguageHypothesis: Codable, Sendable {
    public let languageCode: String
    public let confidence: Float

    public init(languageCode: String, confidence: Float) {
        self.languageCode = languageCode
        self.confidence = confidence
    }
}

public struct NERResult: Codable, Sendable {
    public let entities: [NamedEntity]
    public let language: String?

    public init(entities: [NamedEntity], language: String? = nil) {
        self.entities = entities
        self.language = language
    }
}

public struct NamedEntity: Codable, Sendable {
    public let text: String
    public let tag: String
    public let start: Int
    public let end: Int

    public init(text: String, tag: String, start: Int, end: Int) {
        self.text = text
        self.tag = tag
        self.start = start
        self.end = end
    }
}

public struct EmbeddingResult: Codable, Sendable {
    public let vector: [Float]
    public let dimension: Int
    public let revision: Int?
    public let modelName: String?

    public init(vector: [Float], dimension: Int, revision: Int? = nil, modelName: String? = nil) {
        self.vector = vector
        self.dimension = dimension
        self.revision = revision
        self.modelName = modelName
    }
}

public struct RetrievalResult: Codable, Sendable {
    public let documentId: String
    public let content: String
    public let score: Float
    public let metadata: [String: String]

    public init(documentId: String, content: String, score: Float, metadata: [String: String] = [:]) {
        self.documentId = documentId
        self.content = content
        self.score = score
        self.metadata = metadata
    }
}
