import Foundation
import MacoreFoundation

/// Request to transcribe an audio file to text via on-device speech recognition.
public struct STTRequest: Codable, Sendable {
    /// Path to an audio file (required).
    public let filePath: String
    /// Language locale identifier (e.g. en-US, zh-Hans).
    public let locale: String

    public init(
        filePath: String,
        locale: String = "en-US"
    ) {
        self.filePath = filePath
        self.locale = locale
    }
}

/// Handler for speech-to-text via on-device SFSpeechRecognizer.
///
/// File-based transcription only (no microphone capture).
public struct STTHandler: CommandHandler, Sendable {
    private let sttService: any STTServiceProtocol

    public init(sttService: any STTServiceProtocol) {
        self.sttService = sttService
    }

    /// Transcribe an audio file.
    /// - Parameter request: File path and locale.
    /// - Returns: `CommandResult<STTResult>` with transcribed text and segments.
    /// - Throws: `MacoreError.invalidInput` if the file is not found.
    public func handle(_ request: STTRequest) async throws -> CommandResult<STTResult> {
        let locale = Locale(identifier: request.locale)

        let url = URL(fileURLWithPath: request.filePath)
        guard FileManager.default.fileExists(atPath: request.filePath) else {
            throw MacoreError.invalidInput("Audio file not found: \(request.filePath)")
        }

        return try await sttService.transcribeFile(url: url, locale: locale)
    }
}
