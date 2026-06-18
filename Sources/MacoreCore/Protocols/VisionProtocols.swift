import Foundation
import CoreGraphics
import MacoreFoundation

public protocol OCRServiceProtocol: ServiceLifecycle {
    func recognize(
        _ image: CGImage,
        config: OCRConfig
    ) async throws -> CommandResult<[TextObservation]>
}

public protocol ScreenCaptureProtocol: ServiceLifecycle {
    func captureScreen() async throws -> CommandResult<ScreenCaptureResult>
    func captureWindow(id: CGWindowID) async throws -> CommandResult<ScreenCaptureResult>
}
