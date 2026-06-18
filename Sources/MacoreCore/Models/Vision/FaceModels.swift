import Foundation
import MacoreFoundation

/// Landmark points for a detected face (eyes, nose, mouth, contour).
public struct FaceLandmarks: Codable, Sendable, Equatable {
    public let leftEye: CodablePoint?
    public let rightEye: CodablePoint?
    public let nose: CodablePoint?
    public let mouth: CodablePoint?
    public let faceContour: [CodablePoint]?

    public init(
        leftEye: CGPoint? = nil,
        rightEye: CGPoint? = nil,
        nose: CGPoint? = nil,
        mouth: CGPoint? = nil,
        faceContour: [CGPoint]? = nil
    ) {
        self.leftEye = leftEye.map(CodablePoint.init)
        self.rightEye = rightEye.map(CodablePoint.init)
        self.nose = nose.map(CodablePoint.init)
        self.mouth = mouth.map(CodablePoint.init)
        self.faceContour = faceContour?.map(CodablePoint.init)
    }
}

/// Result of a face-detection operation — bounding box, confidence,
/// and optional landmark data.
public struct FaceDetectResult: Codable, Sendable, Equatable {
    public let boundingBox: CodableRect
    public let confidence: Float
    public let landmarks: FaceLandmarks?

    public init(boundingBox: CGRect, confidence: Float, landmarks: FaceLandmarks? = nil) {
        self.boundingBox = CodableRect(boundingBox)
        self.confidence = confidence
        self.landmarks = landmarks
    }
}
