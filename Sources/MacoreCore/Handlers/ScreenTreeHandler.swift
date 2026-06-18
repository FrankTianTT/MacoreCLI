import Foundation
import CoreGraphics
import MacoreFoundation

/// Request to build a semantic UI tree from the current screen.
public struct ScreenTreeRequest: Codable, Sendable {
    /// Window ID to analyze, or nil for full screen.
    public let windowID: UInt32?
    /// Language code for OCR (e.g. en-US, zh-Hans).
    public let language: String

    public init(windowID: UInt32? = nil, language: String = "en-US") {
        self.windowID = windowID
        self.language = language
    }
}

/// Handler for building a semantic UI tree from the screen.
///
/// Pipeline: screen capture → OCR → spatial clustering → UI pattern recognition.
/// Delegates to injected `ScreenCaptureProtocol`, `OCRServiceProtocol`, and `ScreenTreeBuilding`.
public struct ScreenTreeHandler: CommandHandler, Sendable {
    private let captureService: any ScreenCaptureProtocol
    private let ocrService: any OCRServiceProtocol
    private let treeBuilder: any ScreenTreeBuilding

    public init(
        captureService: any ScreenCaptureProtocol,
        ocrService: any OCRServiceProtocol,
        treeBuilder: any ScreenTreeBuilding
    ) {
        self.captureService = captureService
        self.ocrService = ocrService
        self.treeBuilder = treeBuilder
    }

    /// Capture the screen, run OCR, and build a semantic UI tree.
    /// - Parameter request: Optional window ID and language code.
    /// - Returns: `CommandResult<ScreenTree>` with recognized UI nodes and regions.
    /// - Throws: `MacoreError.frameworkError` if screen capture or PNG decoding fails.
    public func handle(_ request: ScreenTreeRequest) async throws -> CommandResult<ScreenTree> {
        let ocrConfig = OCRConfig(language: request.language, minConfidence: 0.7, fastMode: false)

        let captureResult: CommandResult<ScreenCaptureResult>
        if let windowID = request.windowID {
            captureResult = try await captureService.captureWindow(id: windowID)
        } else {
            captureResult = try await captureService.captureScreen()
        }

        guard let capture = captureResult.data,
              let pngData = capture.base64PNG,
              let pngBytes = Data(base64Encoded: pngData)
        else {
            throw MacoreError.frameworkError("Failed to decode screen capture.")
        }

        // Decode PNG data → CGImage
        guard let dataProvider = CGDataProvider(data: pngBytes as CFData),
              let cgImage = CGImage(
                pngDataProviderSource: dataProvider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
              )
        else {
            throw MacoreError.frameworkError("Failed to create CGImage from PNG data.")
        }

        let ocrResult = try await ocrService.recognize(cgImage, config: ocrConfig)
        let observations = ocrResult.data ?? []
        let tree = try await treeBuilder.buildTree(
            from: observations,
            imageSize: CGSize(width: capture.width, height: capture.height)
        )
        return CommandResult.success(tree, metadata: ocrResult.metadata)
    }
}
