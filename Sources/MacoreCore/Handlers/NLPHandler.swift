import Foundation
import MacoreFoundation

/// Request to tokenize text into word/sentence/paragraph units.
public struct TokenizeRequest: Codable, Sendable {
    /// The text to tokenize.
    public let text: String
    /// Token granularity (word, sentence, paragraph, document).
    public let unit: TokenUnit

    public init(text: String, unit: TokenUnit = .word) {
        self.text = text
        self.unit = unit
    }
}

/// Request to detect the language of input text.
public struct LanguageDetectRequest: Codable, Sendable {
    /// The text to analyze.
    public let text: String

    public init(text: String) {
        self.text = text
    }
}

/// Request to extract named entities (people, places, organizations) from text.
public struct NERRequest: Codable, Sendable {
    /// The text to analyze.
    public let text: String

    public init(text: String) {
        self.text = text
    }
}

/// Handler for NLP utilities: tokenization, language detection, and NER.
///
/// Delegates to an injected `NLPUtilityProtocol` backed by NaturalLanguage framework
/// (NLTokenizer, NLLanguageRecognizer, NLTagger).
public struct NLPHandler: Sendable {
    private let tokenizerService: any NLPUtilityProtocol

    public init(tokenizerService: any NLPUtilityProtocol) {
        self.tokenizerService = tokenizerService
    }

    /// Tokenize text into the specified unit.
    /// - Parameter request: Text and token unit.
    /// - Returns: `TokenizeResult` with tokens and their spans.
    /// - Throws: `MacoreError.invalidInput` if text is empty.
    public func tokenize(_ request: TokenizeRequest) throws -> TokenizeResult {
        guard !request.text.isEmpty else {
            throw MacoreError.invalidInput("Text to tokenize must not be empty.")
        }
        return tokenizerService.tokenize(request.text, unit: request.unit)
    }

    /// Detect the dominant language of input text.
    /// - Parameter request: Text to analyze.
    /// - Returns: `LanguageDetectResult` with language code and confidence.
    /// - Throws: `MacoreError.invalidInput` if text is empty.
    public func detectLanguage(_ request: LanguageDetectRequest) throws -> LanguageDetectResult {
        guard !request.text.isEmpty else {
            throw MacoreError.invalidInput("Text for language detection must not be empty.")
        }
        return tokenizerService.detectLanguage(request.text)
    }

    /// Extract named entities from text.
    /// - Parameter request: Text to analyze.
    /// - Returns: `NERResult` with entities and their tags.
    /// - Throws: `MacoreError.invalidInput` if text is empty.
    public func extractEntities(_ request: NERRequest) throws -> NERResult {
        guard !request.text.isEmpty else {
            throw MacoreError.invalidInput("Text for NER must not be empty.")
        }
        return tokenizerService.extractEntities(request.text)
    }
}
