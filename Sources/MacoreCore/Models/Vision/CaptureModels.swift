import Foundation

/// Result of a screen capture operation — either a file path or a
/// base64-encoded PNG representation of the captured content.
public struct ScreenCaptureResult: Codable, Sendable {
    public let width: Int
    public let height: Int
    public let filePath: String?
    public let base64PNG: String?

    public init(width: Int, height: Int, filePath: String?, base64PNG: String?) {
        self.width = width
        self.height = height
        self.filePath = filePath
        self.base64PNG = base64PNG
    }
}
