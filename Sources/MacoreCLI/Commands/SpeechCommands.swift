import Foundation
import ArgumentParser
import MacoreFoundation
import MacoreCore
import MacoreServices

// MARK: - STT Command

/// Speech-to-text — transcribe an audio file using on-device SFSpeechRecognizer.
struct STTCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "stt",
        abstract: "Transcribe audio file to text using on-device speech recognition."
    )

    @Argument(help: "Path to audio file")
    var filePath: String

    @Option(name: .long, help: "Language locale (e.g. zh-Hans, en-US)")
    var locale = "en-US"

    func run() async throws {
        let handlers = makeSpeechHandlers()
        let result = try await handlers.stt.handle(
            STTRequest(filePath: filePath, locale: locale)
        )
        outputCommandResult(result)
    }
}

// MARK: - TTS Command

/// Text-to-speech — synthesize text to an audio file or play directly through speakers.
struct TTSCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "tts",
        abstract: "Synthesize text to audio file or play directly using on-device speech synthesis."
    )

    @Argument(help: "Text to synthesize")
    var text: String

    @Option(name: .long, help: "Voice identifier")
    var voice = "com.apple.voice.compact.en-US.Samantha"

    @Option(name: .long, help: "Speech rate (0.0–1.0)")
    var rate: Float = 0.5

    @Option(name: .long, help: "Output file path (omitted = temp file).")
    var outputFile: String?

    @Flag(name: .long, help: "Play directly through speakers instead of writing to file")
    var speak = false

    func run() async throws {
        let handlers = makeSpeechHandlers()
        let result = try await handlers.tts.handle(
            TTSRequest(text: text, voice: voice, rate: rate, outputPath: outputFile, speak: speak)
        )
        outputCommandResult(result)
    }
}

// MARK: - DI Registry

private struct SpeechHandlers {
    let stt: STTHandler
    let tts: TTSHandler
}

private func makeSpeechHandlers() -> SpeechHandlers {
    let container = ServiceContainer()

    let sttToken = container.register(STTServiceProtocol.self) { _ in
        SFSpeechRecognizerService()
    }
    let ttsToken = container.register(TTSServiceProtocol.self) { _ in
        AVSpeechSynthesizerService()
    }

    // Resolve dependencies outside register closures to avoid NSLock deadlock.
    let sttService = container.resolve(sttToken)
    let ttsService = container.resolve(ttsToken)

    let sttHdlToken = container.register(STTHandler.self) { _ in
        STTHandler(sttService: sttService)
    }
    let ttsHdlToken = container.register(TTSHandler.self) { _ in
        TTSHandler(ttsService: ttsService)
    }

    return SpeechHandlers(
        stt: container.resolve(sttHdlToken),
        tts: container.resolve(ttsHdlToken)
    )
}
