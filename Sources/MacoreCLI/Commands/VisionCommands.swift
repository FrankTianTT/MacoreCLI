import Foundation
import CoreGraphics
import ArgumentParser
import MacoreFoundation
import MacoreCore
import MacoreServices

// MARK: - Grab Command

/// Screen capture — grab full screen or a specific window.
struct GrabCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "grab",
        abstract: "Capture a screenshot of the current screen or a specific window."
    )

    @Option(name: .long, help: "Window ID to capture (default: full screen)")
    var windowID: UInt32?

    @Flag(name: .shortAndLong, help: "Output base64-encoded PNG (for pipe mode)")
    var outputBase64 = false

    func run() async throws {
        let handlers = makeVisionHandlers()
        let result = try await handlers.grab.handle(GrabRequest(windowID: windowID))

        if let data = result.data {
            if outputBase64, let png = data.base64PNG {
                print(png)
            } else if let path = data.filePath {
                print("Screenshot saved to: \(path)")
            } else {
                outputCommandResult(result)
            }
        } else if let error = result.error {
            throw MacoreError.frameworkError(error.localizedDescription)
        }
    }
}

// MARK: - OCR Command

/// OCR — extract text from an image.
struct OCRCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "ocr",
        abstract: "Extract text from an image using on-device Vision OCR (NPU accelerated)."
    )

    @Argument(help: "Path to image file")
    var imagePath: String

    @Option(name: .long, help: "Language code (e.g. en-US, zh-Hans)")
    var language = "en-US"

    @Flag(name: .shortAndLong, help: "Fast mode (lower accuracy, faster)")
    var fast = false

    func run() async throws {
        let handlers = makeVisionHandlers()
        let result = try await handlers.ocr.handle(
            OCRRequest(imagePath: imagePath, language: language, fastMode: fast)
        )
        outputCommandResult(result)
    }
}

// MARK: - Screen Tree Command

/// Screen tree — build a semantic UI tree from the current screen.
struct ScreenTreeCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "screen-tree",
        abstract: "Build a semantic UI tree from the current screen (OCR → spatial clustering → UI pattern recognition)."
    )

    @Option(name: .long, help: "Window ID to analyze (default: full screen)")
    var windowID: UInt32?

    @Option(name: .long, help: "Language code for OCR")
    var language = "en-US"

    func run() async throws {
        let handlers = makeVisionHandlers()
        let result = try await handlers.screenTree.handle(
            ScreenTreeRequest(windowID: windowID, language: language)
        )
        outputCommandResult(result)
    }
}

// MARK: - Face Detect Command

/// Detect faces in an image with bounding boxes and landmarks.
struct FaceDetectCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "detect-faces",
        abstract: "Detect faces in an image using on-device Vision (NPU accelerated)."
    )

    @Argument(help: "Path to image file")
    var imagePath: String

    @Option(name: .long, help: "Minimum confidence threshold (0.0–1.0)")
    var minConfidence: Float = 0.5

    @Flag(name: .long, help: "Include face landmarks (eyes, nose, mouth)")
    var landmarks = false

    func run() async throws {
        let image = try MacoreFoundation.loadCGImage(from: imagePath)
        let detector = VisionFaceDetector()

        let result: CommandResult<[FaceDetectResult]>
        if landmarks {
            result = try await detector.detectFacesWithLandmarks(image, minConfidence: minConfidence)
        } else {
            result = try await detector.detectFaces(image, minConfidence: minConfidence)
        }
        outputCommandResult(result)
    }
}

// MARK: - Barcode / QR Detect Command

/// Detect barcodes and QR codes in an image.
struct BarcodeCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "detect-barcode",
        abstract: "Detect barcodes and QR codes in an image using on-device Vision."
    )

    @Argument(help: "Path to image file")
    var imagePath: String

    func run() async throws {
        let image = try MacoreFoundation.loadCGImage(from: imagePath)
        let detector = VisionBarcodeDetector()
        let result = try await detector.detectBarcodes(image)
        outputCommandResult(result)
    }
}

// MARK: - Person Segmentation Command

/// Generate a person segmentation mask for an image.
struct SegmentCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "segment-person",
        abstract: "Generate a person segmentation mask using on-device Vision (NPU accelerated)."
    )

    @Argument(help: "Path to image file")
    var imagePath: String

    func run() async throws {
        let image = try MacoreFoundation.loadCGImage(from: imagePath)
        let segmenter = VisionSegmentationService()
        let result = try await segmenter.generatePersonMask(image)
        outputCommandResult(result)
    }
}

// MARK: - DI Registry

/// Holds pre-wired handler instances for Vision commands.
private struct VisionHandlers {
    let grab: GrabHandler
    let ocr: OCRHandler
    let screenTree: ScreenTreeHandler
}

private func makeVisionHandlers() -> VisionHandlers {
    let container = ServiceContainer()

    let captureToken = container.register(ScreenCaptureProtocol.self) { _ in ScreenCaptureKitService() }
    let ocrToken = container.register(OCRServiceProtocol.self) { _ in VisionOCRService() }
    let treeToken = container.register(ScreenTreeBuilding.self) { _ in
        ScreenTreeBuilder(clusterer: DefaultSpatialClusterer(), patternMatcher: HeuristicPatternMatcher())
    }

    // Resolve dependencies outside register closures to avoid deadlock:
    // register() acquires NSLock, and calling resolve() inside the factory
    // would try to acquire the same non-recursive lock.
    let captureService = container.resolve(captureToken)
    let ocrService = container.resolve(ocrToken)
    let treeBuilder = container.resolve(treeToken)

    let grabToken = container.register(GrabHandler.self) { _ in
        GrabHandler(captureService: captureService)
    }
    let ocrHdlToken = container.register(OCRHandler.self) { _ in
        OCRHandler(ocrService: ocrService)
    }
    let treeHdlToken = container.register(ScreenTreeHandler.self) { _ in
        ScreenTreeHandler(
            captureService: captureService,
            ocrService: ocrService,
            treeBuilder: treeBuilder
        )
    }

    return VisionHandlers(
        grab: container.resolve(grabToken),
        ocr: container.resolve(ocrHdlToken),
        screenTree: container.resolve(treeHdlToken)
    )
}

