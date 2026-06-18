import Foundation
import CoreGraphics
import ScreenCaptureKit
import MacoreCore
import MacoreFoundation

/// Screen capture adapter using ScreenCaptureKit (macOS 13+).
public final class ScreenCaptureKitService: ScreenCaptureProtocol {
    private let logger = Logger(level: .info)

    public init() {}

    public func warmUp() async throws {
        let granted = await requestPermission()
        if !granted {
            throw MacoreError.permissionDenied(
                "Screen recording permission required. Grant in System Settings > Privacy & Security > Screen Recording."
            )
        }
    }

    public func healthCheck() async -> Bool {
        await requestPermission()
    }


    public func captureScreen() async throws -> CommandResult<ScreenCaptureResult> {
        let start = ContinuousClock.Instant.now

        guard await requestPermission() else {
            throw MacoreError.permissionDenied("Screen recording permission denied.")
        }

        do {
            let content = try await SCShareableContent.current
            guard let display = content.displays.first else {
                throw MacoreError.frameworkError("No displays available.")
            }

            let filter = SCContentFilter(display: display, excludingWindows: [])
            let config = SCStreamConfiguration()
            // Use CGDisplayCopyDisplayMode for the true framebuffer pixel size.
            // SCDisplay.width/height and CGDisplayPixelsWide/High return logical
            // points on Retina displays; the display mode gives native pixels.
            if let mode = CGDisplayCopyDisplayMode(display.displayID) {
                config.width = mode.pixelWidth
                config.height = mode.pixelHeight
            } else {
                config.width = display.width
                config.height = display.height
            }

            let image = try await SCScreenshotManager.captureImage(
                contentFilter: filter,
                configuration: config
            )

            let pngData = encodeToBase64PNG(image)

            let result = ScreenCaptureResult(
                width: image.width,
                height: image.height,
                filePath: nil,
                base64PNG: pngData
            )
            return CommandResult.success(result, metadata: .screenCapture(start: start))
        } catch {
            throw MacoreError.frameworkError("Screen capture failed: \(error.localizedDescription)")
        }
    }

    public func captureWindow(id: CGWindowID) async throws -> CommandResult<ScreenCaptureResult> {
        let start = ContinuousClock.Instant.now

        guard await requestPermission() else {
            throw MacoreError.permissionDenied("Screen recording permission denied.")
        }

        do {
            let content = try await SCShareableContent.current

            guard let window = content.windows.first(where: { $0.windowID == id }) else {
                throw MacoreError.invalidInput("Window with ID \(id) not found. Use a valid CGWindowID.")
            }

            let filter = SCContentFilter(desktopIndependentWindow: window)
            let config = SCStreamConfiguration()
            config.width = Int(window.frame.width)
            config.height = Int(window.frame.height)

            let image = try await SCScreenshotManager.captureImage(
                contentFilter: filter,
                configuration: config
            )

            let pngData = encodeToBase64PNG(image)

            let result = ScreenCaptureResult(
                width: image.width,
                height: image.height,
                filePath: nil,
                base64PNG: pngData
            )
            return CommandResult.success(result, metadata: .screenCapture(start: start))
        } catch let error as MacoreError {
            throw error
        } catch {
            throw MacoreError.frameworkError("Window capture failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Private

    private func encodeToBase64PNG(_ image: CGImage) -> String? {
        NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.base64EncodedString()
    }

    private func requestPermission() async -> Bool {
        do {
            _ = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            return true
        } catch {
            logger.warning("ScreenCaptureKit permission: \(error.localizedDescription)")
            return false
        }
    }
}
