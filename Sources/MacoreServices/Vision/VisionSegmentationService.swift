import Foundation
import Vision
import CoreGraphics
import CoreImage
import AppKit
import MacoreCore
import MacoreFoundation

public final class VisionSegmentationService {
    private let logger = Logger(level: .info)

    public init() {}

    public func warmUp() async throws {
        let dummy = try MacoreFoundation.createDummyImage()
        _ = try await generatePersonMask(dummy)
        logger.info("Vision Segmentation warmed up on NPU.")
    }

    public func healthCheck() async -> Bool { true }


    public func generatePersonMask(
        _ image: CGImage
    ) async throws -> CommandResult<SegmentationResult> {
        let start = ContinuousClock.Instant.now

        let request = VNGeneratePersonSegmentationRequest()
        request.qualityLevel = .accurate
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8

        let handler = VNImageRequestHandler(cgImage: image)

        return try await withCheckedThrowingContinuation { continuation in
            do {
                try handler.perform([request])

                guard let result = request.results?.first else {
                    continuation.resume(returning: CommandResult.success(
                        SegmentationResult(maskBase64: "", width: 0, height: 0),
                        metadata: .vision(start: start)
                    ))
                    return
                }

                // Convert CVPixelBuffer → CGImage → PNG base64
                let maskPixelBuffer = result.pixelBuffer
                let maskImage = self.convertToCGImage(maskPixelBuffer)
                let pngData = self.encodePNG(maskImage)
                let base64 = pngData?.base64EncodedString() ?? ""

                let segResult = SegmentationResult(
                    maskBase64: base64,
                    width: maskImage?.width ?? 0,
                    height: maskImage?.height ?? 0
                )

                continuation.resume(returning: CommandResult.success(
                    segResult,
                    metadata: .vision(start: start)
                ))
            } catch {
                continuation.resume(throwing: MacoreError.frameworkError(
                    "Person segmentation failed: \(error.localizedDescription)"
                ))
            }
        }
    }

    // MARK: - Private

    private func convertToCGImage(_ pixelBuffer: CVPixelBuffer) -> CGImage? {
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        let context = CIContext()
        return context.createCGImage(ciImage, from: ciImage.extent)
    }

    private func encodePNG(_ image: CGImage?) -> Data? {
        guard let image else { return nil }
        let rep = NSBitmapImageRep(cgImage: image)
        return rep.representation(using: .png, properties: [:])
    }
}
