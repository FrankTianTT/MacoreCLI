import Foundation
import MacoreFoundation

public protocol STTServiceProtocol: ServiceLifecycle {
    /// Transcribe an audio file using on-device speech recognition.
    func transcribeFile(
        url: URL,
        locale: Locale
    ) async throws -> CommandResult<STTResult>
}

public protocol TTSServiceProtocol: ServiceLifecycle {
    func synthesize(
        text: String,
        voice: String,
        rate: Float,
        output url: URL
    ) async throws -> CommandResult<TTSResult>

    func speak(
        text: String,
        voice: String,
        rate: Float
    ) async throws -> CommandResult<TTSResult>
}

public protocol NLPUtilityProtocol: Sendable {
    func tokenize(_ text: String, unit: TokenUnit) -> TokenizeResult
    func detectLanguage(_ text: String) -> LanguageDetectResult
    func extractEntities(_ text: String) -> NERResult
}

public protocol EmbeddingServiceProtocol: ServiceLifecycle {
    func embed(
        _ text: String,
        revision: Int?
    ) async throws -> CommandResult<EmbeddingResult>
}
