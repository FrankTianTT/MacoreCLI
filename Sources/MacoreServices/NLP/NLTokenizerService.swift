import Foundation
import NaturalLanguage
import MacoreCore

public final class NLTokenizerService: NLPUtilityProtocol, @unchecked Sendable {

    public init() {}

    // MARK: - Tokenization

    /// Tokenize text with the specified unit.
    public func tokenize(_ text: String, unit: TokenUnit = .word) -> TokenizeResult {
        let tokenizer = NLTokenizer(unit: nlTokenUnit(for: unit))
        tokenizer.string = text

        let lang = detectLanguageQuick(text)
        if let lang = lang {
            tokenizer.setLanguage(lang)
        }

        var tokens: [TokenInfo] = []
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let start = text.utf16.distance(from: text.startIndex, to: range.lowerBound)
            let end = text.utf16.distance(from: text.startIndex, to: range.upperBound)
            let tokenText = String(text[range])
            tokens.append(TokenInfo(text: tokenText, start: start, end: end))
            return true
        }

        return TokenizeResult(tokens: tokens, unit: unit, language: lang?.rawValue)
    }

    // MARK: - Language Detection

    /// Detect the language of the input text.
    public func detectLanguage(_ text: String) -> LanguageDetectResult {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)

        let hypotheses = recognizer.languageHypotheses(withMaximum: 5)
        let sorted = hypotheses.sorted { $0.value > $1.value }

        let primary = sorted.first
        let langHypotheses = sorted.map {
            LanguageHypothesis(languageCode: $0.key.rawValue, confidence: Float($0.value))
        }

        return LanguageDetectResult(
            languageCode: primary?.key.rawValue ?? "und",
            confidence: primary.map { Float($0.value) } ?? 0,
            hypotheses: langHypotheses
        )
    }

    // MARK: - Named Entity Recognition

    /// Extract named entities from text.
    public func extractEntities(_ text: String) -> NERResult {
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text

        let lang = detectLanguageQuick(text)
        if let lang = lang {
            tagger.setLanguage(lang, range: text.startIndex..<text.endIndex)
        }

        var entities: [NamedEntity] = []
        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .nameType,
            options: [.joinNames, .omitPunctuation]
        ) { tag, tokenRange in
            guard let tag = tag, tag != .other else { return true }
            let start = text.utf16.distance(from: text.startIndex, to: tokenRange.lowerBound)
            let end = text.utf16.distance(from: text.startIndex, to: tokenRange.upperBound)
            let entityText = String(text[tokenRange])
            entities.append(NamedEntity(text: entityText, tag: tag.rawValue, start: start, end: end))
            return true
        }

        return NERResult(entities: entities, language: lang?.rawValue)
    }

    // MARK: - Private

    private func detectLanguageQuick(_ text: String) -> NLLanguage? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        return recognizer.dominantLanguage
    }

    private func nlTokenUnit(for unit: TokenUnit) -> NLTokenUnit {
        switch unit {
        case .word:      return .word
        case .sentence:  return .sentence
        case .paragraph: return .paragraph
        case .document:  return .document
        }
    }
}
