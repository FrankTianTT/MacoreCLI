import Foundation

/// Result of a foreground-segmentation operation — a base64-encoded
/// mask image at the given pixel dimensions.
public struct SegmentationResult: Codable, Sendable {
    public let maskBase64: String
    public let width: Int
    public let height: Int

    public init(maskBase64: String, width: Int, height: Int) {
        self.maskBase64 = maskBase64
        self.width = width
        self.height = height
    }
}
