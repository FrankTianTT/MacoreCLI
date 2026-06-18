import Foundation
import CoreGraphics
import MacoreFoundation

/// Request to extract text from an image via on-device OCR.
public struct OCRRequest: Codable, Sendable {
    /// Path to the image file.
    public let imagePath: String?
    /// Language code (e.g. en-US, zh-Hans).
    public let language: String
    /// Whether to use fast mode (lower accuracy, faster).
    public let fastMode: Bool

    public init(imagePath: String? = nil, language: String = "en-US", fastMode: Bool = false) {
        self.imagePath = imagePath
        self.language = language
        self.fastMode = fastMode
    }
}

/// Handler for on-device OCR via the Vision framework (NPU accelerated).
///
/// Loads the image from disk, builds an `OCRConfig`, and delegates to the
/// injected `OCRServiceProtocol`.
public struct OCRHandler: CommandHandler, Sendable {
    private let ocrService: any OCRServiceProtocol

    public init(ocrService: any OCRServiceProtocol) {
        self.ocrService = ocrService
    }

    /// Extract text observations from an image.
    /// - Parameter request: Image path, language, and fast mode flag.
    /// - Returns: `CommandResult<[TextObservation]>` with recognized text regions.
    /// - Throws: `MacoreError.invalidInput` if image path is nil or the file cannot be loaded.
    public func handle(_ request: OCRRequest) async throws -> CommandResult<[TextObservation]> {
        let config = OCRConfig(
            language: request.language,
            minConfidence: 0.7,
            fastMode: request.fastMode
        )

        guard let path = request.imagePath else {
            throw MacoreError.invalidInput("Image path required.")
        }

        let image = try loadCGImage(from: path)

        return try await ocrService.recognize(image, config: config)
    }
}
