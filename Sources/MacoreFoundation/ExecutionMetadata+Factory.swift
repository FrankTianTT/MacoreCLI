import Foundation

extension ExecutionMetadata {
    /// Convenience: record metadata for Vision services (ANE-accelerated).
    public static func vision(start: ContinuousClock.Instant) -> ExecutionMetadata {
        .record(start: start, frameworkVersion: "Vision", hardwareAcceleration: .ane)
    }

    /// Convenience: record metadata for NaturalLanguage services (CPU).
    public static func naturalLanguage(start: ContinuousClock.Instant) -> ExecutionMetadata {
        .record(start: start, frameworkVersion: "NaturalLanguage", hardwareAcceleration: .cpu)
    }

    /// Convenience: record metadata for Speech services (CPU).
    public static func speech(start: ContinuousClock.Instant) -> ExecutionMetadata {
        .record(start: start, frameworkVersion: "Speech", hardwareAcceleration: .cpu)
    }

    /// Convenience: record metadata for AVFAudio services (CPU).
    public static func avfAudio(start: ContinuousClock.Instant) -> ExecutionMetadata {
        .record(start: start, frameworkVersion: "AVFAudio", hardwareAcceleration: .cpu)
    }

    /// Convenience: record metadata for ScreenCaptureKit services (GPU).
    public static func screenCapture(start: ContinuousClock.Instant) -> ExecutionMetadata {
        .record(start: start, frameworkVersion: "ScreenCaptureKit", hardwareAcceleration: .gpu)
    }
}
