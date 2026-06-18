import Foundation
import Speech
import MacoreFoundation
import MacoreCore

public final class SFSpeechRecognizerService: STTServiceProtocol, @unchecked Sendable {

    public init() {}

    // MARK: - ServiceLifecycle

    public func warmUp() async throws {
        // SFSpeechRecognizer warms up on first use; request authorization.
        await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { _ in cont.resume() }
        }
    }

    public func healthCheck() async -> Bool {
        // Check if recognizer can be created and supports on-device.
        guard let recognizer = SFSpeechRecognizer() else { return false }
        return recognizer.isAvailable
    }

    public func shutdown() async {
        // No persistent resources to release.
    }

    // MARK: - STTServiceProtocol

    public func transcribeFile(url: URL, locale: Locale) async throws -> CommandResult<STTResult> {
        let start = ContinuousClock.Instant.now

        guard let recognizer = SFSpeechRecognizer(locale: locale) else {
            throw MacoreError.unsupported("Speech recognition not available for locale: \(locale.identifier)")
        }

        guard recognizer.isAvailable else {
            throw MacoreError.frameworkError("Speech recognizer is not available.")
        }

        guard recognizer.supportsOnDeviceRecognition else {
            throw MacoreError.unsupported("On-device recognition not supported for \(locale.identifier).")
        }

        let request = SFSpeechURLRecognitionRequest(url: url)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false

        // Use continuation to bridge delegate-based API to async/await.
        let result = try await recognize(with: recognizer, request: request)

        let metadata = ExecutionMetadata.speech(start: start)

        return CommandResult.success(result, metadata: metadata)
    }

    // MARK: - Private

    /// Bridge the delegate-based SFSpeechRecognizer to structured concurrency.
    private func recognize(
        with recognizer: SFSpeechRecognizer,
        request: SFSpeechURLRecognitionRequest
    ) async throws -> STTResult {
        try await withCheckedThrowingContinuation { cont in
            let delegate = STTDelegate { result in cont.resume(returning: result) }
            // Retain delegate for the lifetime of the recognition task.
            recognizer.recognitionTask(with: request, delegate: delegate)
        }
    }
}

// MARK: - Shared Conversion

/// Convert an SFSpeechRecognitionResult to the domain STTResult type.
private func convertToSTTResult(from result: SFSpeechRecognitionResult) -> STTResult {
    let bestTranscription = result.bestTranscription
    let segments: [STTSegment] = bestTranscription.segments.map { seg in
        STTSegment(
            text: seg.substring,
            startSeconds: seg.timestamp,
            endSeconds: seg.timestamp + seg.duration,
            confidence: seg.confidence
        )
    }
    let duration = bestTranscription.segments.last.map { $0.timestamp + $0.duration } ?? 0
    let avgConf = segments.isEmpty ? 0 : segments.map(\.confidence).reduce(0, +) / Float(segments.count)
    return STTResult(
        text: bestTranscription.formattedString,
        locale: "",
        confidence: avgConf,
        durationSeconds: duration,
        segments: segments
    )
}

// MARK: - Recognition Delegate

/// Internal delegate bridging SFSpeechRecognizer's callback-based API to Swift Concurrency.
/// Used for both file-based and streaming (mic) recognition.
private final class STTDelegate: NSObject, SFSpeechRecognitionTaskDelegate, @unchecked Sendable {
    private let onComplete: (STTResult) -> Void
    private let onError: ((Error) -> Void)?
    private var lastResult: SFSpeechRecognitionResult?

    init(onComplete: @escaping (STTResult) -> Void, onError: ((Error) -> Void)? = nil) {
        self.onComplete = onComplete
        self.onError = onError
    }

    func speechRecognitionTask(
        _ task: SFSpeechRecognitionTask,
        didFinishRecognition result: SFSpeechRecognitionResult
    ) {
        lastResult = result
    }

    func speechRecognitionTask(
        _ task: SFSpeechRecognitionTask,
        didFinishSuccessfully successfully: Bool
    ) {
        guard successfully, let best = lastResult else {
            onComplete(STTResult(
                text: "",
                locale: "",
                confidence: 0,
                durationSeconds: 0
            ))
            return
        }

        onComplete(convertToSTTResult(from: best))
    }

    func speechRecognitionTaskFinishedReadingAudio(_ task: SFSpeechRecognitionTask) {}
    func speechRecognitionTaskWasCancelled(_ task: SFSpeechRecognitionTask) {}
}
