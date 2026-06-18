import Foundation
import Vision
import MacoreCore
import MacoreFoundation

public final class VisionBarcodeDetector {
    private let logger = Logger(level: .info)

    public init() {}

    public func warmUp() async throws {
        let dummy = try MacoreFoundation.createDummyImage()
        _ = try await detectBarcodes(dummy)
        logger.info("Vision Barcode Detector warmed up on NPU.")
    }

    public func healthCheck() async -> Bool { true }


    public func detectBarcodes(
        _ image: CGImage
    ) async throws -> CommandResult<[BarcodeDetectResult]> {
        let start = ContinuousClock.Instant.now

        let request = VNDetectBarcodesRequest()
        let handler = VNImageRequestHandler(cgImage: image)

        return try await withCheckedThrowingContinuation { continuation in
            do {
                try handler.perform([request])

                guard let results = request.results else {
                    continuation.resume(returning: CommandResult.success(
                        [],
                        metadata: .vision(start: start)
                    ))
                    return
                }

                let observations: [BarcodeDetectResult] = results.compactMap { barcode in
                    guard let payload = barcode.payloadStringValue else { return nil }
                    return BarcodeDetectResult(
                        payload: payload,
                        type: barcode.symbology.rawValue,
                        boundingBox: barcode.boundingBox
                    )
                }

                continuation.resume(returning: CommandResult.success(
                    observations,
                    metadata: .vision(start: start)
                ))
            } catch {
                continuation.resume(throwing: MacoreError.frameworkError(
                    "Barcode detection failed: \(error.localizedDescription)"
                ))
            }
        }
    }
}
