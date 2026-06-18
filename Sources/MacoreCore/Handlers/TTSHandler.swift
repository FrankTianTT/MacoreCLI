import Foundation
import MacoreFoundation

/// Request to synthesize or speak text via on-device speech synthesis.
public struct TTSRequest: Codable, Sendable {
    /// The text to synthesize.
    public let text: String
    /// Voice identifier (default: en-US Samantha).
    public let voice: String
    /// Speech rate (0.0–1.0).
    public let rate: Float
    /// Output file path, or nil for a temp file.
    public let outputPath: String?
    /// Whether to play directly through speakers instead of writing a file.
    public let speak: Bool

    public init(
        text: String,
        voice: String = "com.apple.voice.compact.en-US.Samantha",
        rate: Float = 0.5,
        outputPath: String? = nil,
        speak: Bool = false
    ) {
        self.text = text
        self.voice = voice
        self.rate = rate
        self.outputPath = outputPath
        self.speak = speak
    }
}

/// Handler for text-to-speech via on-device AVSpeechSynthesizer.
///
/// Supports file output and direct speaker playback.
public struct TTSHandler: CommandHandler, Sendable {
    private let ttsService: any TTSServiceProtocol

    public init(ttsService: any TTSServiceProtocol) {
        self.ttsService = ttsService
    }

    /// Synthesize speech from text, either to a file or played directly.
    /// - Parameter request: Text, voice, rate, output path, and speak flag.
    /// - Returns: `CommandResult<TTSResult>` with output file path and duration.
    public func handle(_ request: TTSRequest) async throws -> CommandResult<TTSResult> {
        if request.speak {
            return try await ttsService.speak(
                text: request.text,
                voice: request.voice,
                rate: request.rate
            )
        }

        let outputURL: URL
        if let path = request.outputPath {
            outputURL = URL(fileURLWithPath: path)
        } else {
            let tempDir = FileManager.default.temporaryDirectory
            outputURL = tempDir.appendingPathComponent("macore_tts_\(UUID().uuidString).aac")
        }

        return try await ttsService.synthesize(
            text: request.text,
            voice: request.voice,
            rate: request.rate,
            output: outputURL
        )
    }
}
