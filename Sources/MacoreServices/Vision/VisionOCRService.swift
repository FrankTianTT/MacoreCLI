import Foundation
import Vision
import MacoreCore
import MacoreFoundation

public final class VisionOCRService: OCRServiceProtocol {
    private let logger = Logger(level: .info)

    public init() {}

    public func warmUp() async throws {
        let dummy = try MacoreFoundation.createDummyImage()
        _ = try await recognize(dummy, config: OCRConfig.fast)
        logger.info("Vision OCR model warmed up on NPU.")
    }

    public func healthCheck() async -> Bool { true }


    public func recognize(
        _ image: CGImage,
        config: OCRConfig
    ) async throws -> CommandResult<[MacoreCore.TextObservation]> {
        let start = ContinuousClock.Instant.now

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = config.fastMode ? .fast : .accurate
        request.recognitionLanguages = [config.language]
        request.usesLanguageCorrection = !config.fastMode
        request.minimumTextHeight = 0.01

        let handler = VNImageRequestHandler(cgImage: image)

        return try await withCheckedThrowingContinuation { continuation in
            do {
                try handler.perform([request])
                guard let observations = request.results else {
                    let empty: [MacoreCore.TextObservation] = []
                    continuation.resume(returning: CommandResult.success(empty, metadata: .vision(start: start)))
                    return
                }

                let results: [MacoreCore.TextObservation] = observations.compactMap { obs in
                    guard let candidate = obs.topCandidates(1).first,
                          candidate.confidence >= config.minConfidence
                    else { return nil }
                    return MacoreCore.TextObservation(
                        text: candidate.string,
                        boundingBox: obs.boundingBox,
                        confidence: candidate.confidence
                    )
                }

                continuation.resume(returning: CommandResult.success(results, metadata: .vision(start: start)))
            } catch {
                continuation.resume(throwing: MacoreError.frameworkError(
                    "Vision OCR failed: \(error.localizedDescription)"
                ))
            }
        }
    }
}
