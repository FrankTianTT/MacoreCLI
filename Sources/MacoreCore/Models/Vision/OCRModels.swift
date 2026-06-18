import Foundation

public struct OCRConfig: Codable, Sendable {
    public let language: String
    public let minConfidence: Float
    public let fastMode: Bool

    public init(language: String = "en-US", minConfidence: Float = 0.7, fastMode: Bool = false) {
        self.language = language
        self.minConfidence = minConfidence
        self.fastMode = fastMode
    }

    public static let fast = OCRConfig(fastMode: true)
}
