import Foundation
import MacoreFoundation

/// Request to capture the screen or a specific window.
public struct GrabRequest: Codable, Sendable {
    /// Window ID to capture, or nil for full screen.
    public let windowID: UInt32?

    public init(windowID: UInt32? = nil) {
        self.windowID = windowID
    }
}

/// Handler for screen capture via ScreenCaptureKit.
///
/// Delegates to the injected `ScreenCaptureProtocol` for full-screen or window capture.
public struct GrabHandler: CommandHandler, Sendable {
    private let captureService: any ScreenCaptureProtocol

    public init(captureService: any ScreenCaptureProtocol) {
        self.captureService = captureService
    }

    /// Capture the screen or a specific window.
    /// - Parameter request: Optional window ID (nil = full screen).
    /// - Returns: `CommandResult<ScreenCaptureResult>` with PNG data or file path.
    public func handle(_ request: GrabRequest) async throws -> CommandResult<ScreenCaptureResult> {
        if let windowID = request.windowID {
            return try await captureService.captureWindow(id: windowID)
        }
        return try await captureService.captureScreen()
    }
}
