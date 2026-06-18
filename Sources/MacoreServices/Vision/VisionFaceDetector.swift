import Foundation
import Vision
import MacoreCore
import MacoreFoundation

public final class VisionFaceDetector {
    private let logger = Logger(level: .info)

    public init() {}

    public func warmUp() async throws {
        let dummy = try MacoreFoundation.createDummyImage()
        _ = try await detectFaces(dummy, minConfidence: 0.5)
        logger.info("Vision Face Detector warmed up on NPU.")
    }

    public func healthCheck() async -> Bool { true }


    public func detectFaces(
        _ image: CGImage,
        minConfidence: Float = 0.5
    ) async throws -> CommandResult<[FaceDetectResult]> {
        let start = ContinuousClock.Instant.now

        // Face rectangle detection
        let faceRequest = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(cgImage: image)

        return try await withCheckedThrowingContinuation { continuation in
            do {
                try handler.perform([faceRequest])

                guard let faceResults = faceRequest.results, !faceResults.isEmpty else {
                    continuation.resume(returning: CommandResult.success(
                        [],
                        metadata: .vision(start: start)
                    ))
                    return
                }

                // Face rectangle detection only; landmarks require detectFacesWithLandmarks
                let observations: [FaceDetectResult] = faceResults.compactMap { face in
                    guard face.confidence >= minConfidence else { return nil }
                    return FaceDetectResult(
                        boundingBox: face.boundingBox,
                        confidence: face.confidence,
                        landmarks: nil  // landmarks require separate request
                    )
                }

                continuation.resume(returning: CommandResult.success(
                    observations,
                    metadata: .vision(start: start)
                ))
            } catch {
                continuation.resume(throwing: MacoreError.frameworkError(
                    "Face detection failed: \(error.localizedDescription)"
                ))
            }
        }
    }

    /// Detect faces with landmark points (eyes, nose, mouth).
    public func detectFacesWithLandmarks(
        _ image: CGImage,
        minConfidence: Float = 0.5
    ) async throws -> CommandResult<[FaceDetectResult]> {
        let start = ContinuousClock.Instant.now

        let faceLandmarksRequest = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cgImage: image)

        return try await withCheckedThrowingContinuation { continuation in
            do {
                try handler.perform([faceLandmarksRequest])

                guard let results = faceLandmarksRequest.results else {
                    continuation.resume(returning: CommandResult.success(
                        [],
                        metadata: .vision(start: start)
                    ))
                    return
                }

                let observations: [FaceDetectResult] = results.compactMap { face in
                    guard face.confidence >= minConfidence else { return nil }

                    let landmarks = FaceLandmarks(
                        leftEye: face.landmarks?.leftEye?.normalizedPoints.first,
                        rightEye: face.landmarks?.rightEye?.normalizedPoints.first,
                        nose: face.landmarks?.nose?.normalizedPoints.first,
                        mouth: face.landmarks?.medianLine?.normalizedPoints.first,
                        faceContour: face.landmarks?.faceContour?.normalizedPoints.map { $0 }
                    )

                    return FaceDetectResult(
                        boundingBox: face.boundingBox,
                        confidence: face.confidence,
                        landmarks: landmarks
                    )
                }

                continuation.resume(returning: CommandResult.success(
                    observations,
                    metadata: .vision(start: start)
                ))
            } catch {
                continuation.resume(throwing: MacoreError.frameworkError(
                    "Face landmark detection failed: \(error.localizedDescription)"
                ))
            }
        }
    }

}
