import Foundation
import AVFoundation
import MacoreFoundation
import MacoreCore

public final class AVSpeechSynthesizerService: TTSServiceProtocol, @unchecked Sendable {

    public init() {}

    // MARK: - ServiceLifecycle

    public func warmUp() async throws {
        // AVSpeechSynthesizer initializes lazily; no explicit warm-up needed.
    }

    public func healthCheck() async -> Bool {
        // AVSpeechSynthesizer is always available on macOS.
        true
    }


    // MARK: - TTSServiceProtocol

    public func synthesize(
        text: String,
        voice: String,
        rate: Float,
        output url: URL
    ) async throws -> CommandResult<TTSResult> {
        let start = ContinuousClock.Instant.now

        guard !text.isEmpty else {
            throw MacoreError.invalidInput("Text to synthesize must not be empty.")
        }

        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * rate
        utterance.voice = AVSpeechSynthesisVoice(identifier: voice)

        let duration = try await synthesizeToFile(utterance: utterance, output: url)

        let metadata = ExecutionMetadata.avfAudio(start: start)

        let result = TTSResult(
            filePath: url.path,
            durationSeconds: duration,
            format: url.pathExtension.lowercased()
        )

        return CommandResult.success(result, metadata: metadata)
    }

    public func speak(
        text: String,
        voice: String,
        rate: Float
    ) async throws -> CommandResult<TTSResult> {
        let start = ContinuousClock.Instant.now

        guard !text.isEmpty else {
            throw MacoreError.invalidInput("Text to speak must not be empty.")
        }

        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * rate
        utterance.voice = AVSpeechSynthesisVoice(identifier: voice)

        let duration: Double = try await withCheckedThrowingContinuation { cont in
            let synthesizer = AVSpeechSynthesizer()
            let delegate = TTSDelegate { elapsed in
                cont.resume(returning: elapsed)
            }
            delegate.retainSynthesizer(synthesizer)
            synthesizer.delegate = delegate
            synthesizer.speak(utterance)
        }

        let metadata = ExecutionMetadata.avfAudio(start: start)

        let result = TTSResult(
            filePath: "(direct playback)",
            durationSeconds: duration,
            format: "speak"
        )

        return CommandResult.success(result, metadata: metadata)
    }

    // MARK: - Private

    private func synthesizeToFile(
        utterance: AVSpeechUtterance,
        output url: URL
    ) async throws -> Double {
        try await withCheckedThrowingContinuation { cont in
            let synthesizer = AVSpeechSynthesizer()

            // AVSpeechSynthesizer doesn't natively write to file on macOS — bridge via delegate + AVAudioFile.
            let delegate = TTSDelegate(
                onComplete: { duration in cont.resume(returning: duration) }
            )

            synthesizer.delegate = delegate
            synthesizer.write(utterance) { buffer in
                guard let pcmBuffer = buffer as? AVAudioPCMBuffer else { return }

                if delegate.outputFile == nil {
                    let settings: [String: Any] = [
                        AVFormatIDKey: kAudioFormatMPEG4AAC,
                        AVSampleRateKey: pcmBuffer.format.sampleRate,
                        AVNumberOfChannelsKey: pcmBuffer.format.channelCount,
                    ]
                    do {
                        delegate.outputFile = try AVAudioFile(
                            forWriting: url,
                            settings: settings
                        )
                    } catch {
                        cont.resume(throwing: MacoreError.frameworkError("Cannot create audio file: \(error)"))
                        return
                    }
                }

                do {
                    try delegate.outputFile?.write(from: pcmBuffer)
                } catch {
                    cont.resume(throwing: MacoreError.frameworkError("Audio write failed: \(error)"))
                }
            }

            delegate.retainSynthesizer(synthesizer)
        }
    }
}

/// Internal delegate for AVSpeechSynthesizer — used for both file synthesis and direct playback.
private final class TTSDelegate: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
    private let onComplete: (Double) -> Void
    private var startTime: ContinuousClock.Instant = .now
    var outputFile: AVAudioFile?
    private var synthesizer: AVSpeechSynthesizer?

    init(onComplete: @escaping (Double) -> Void) {
        self.onComplete = onComplete
        self.startTime = .now
    }

    func retainSynthesizer(_ synth: AVSpeechSynthesizer) {
        self.synthesizer = synth
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let elapsed = ContinuousClock.Instant.now - startTime
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1_000_000_000_000_000_000
        onComplete(seconds)
        self.synthesizer = nil
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        self.synthesizer = nil
    }
}
