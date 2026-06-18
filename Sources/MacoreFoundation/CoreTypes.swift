import Foundation

// MARK: - Hardware Acceleration Type

/// The hardware unit used for acceleration.
public enum HardwareType: String, Codable, Sendable {
    case ane  // Apple Neural Engine (16-core NPU)
    case gpu  // GPU compute
    case cpu  // CPU fallback
}

// MARK: - Execution Metadata

/// Metadata recorded for every service operation.
public struct ExecutionMetadata: Codable, Sendable {
    /// Wall-clock duration in milliseconds
    public let durationMs: Double
    /// Apple framework version string (e.g. "Vision 6.0")
    public let frameworkVersion: String
    /// Which hardware unit handled the computation
    public let hardwareAcceleration: HardwareType
    /// Timestamp of operation start (ISO 8601)
    public let timestamp: Date

    public init(
        durationMs: Double,
        frameworkVersion: String,
        hardwareAcceleration: HardwareType,
        timestamp: Date = Date()
    ) {
        self.durationMs = durationMs
        self.frameworkVersion = frameworkVersion
        self.hardwareAcceleration = hardwareAcceleration
        self.timestamp = timestamp
    }

    /// Factory for recording at the completion of an operation.
    /// `start` should be captured via `ContinuousClock.Instant.now`.
    public static func record(
        start: ContinuousClock.Instant,
        frameworkVersion: String,
        hardwareAcceleration: HardwareType
    ) -> ExecutionMetadata {
        let duration = ContinuousClock.Instant.now - start
        let ms = Double(duration.components.attoseconds) / 1_000_000_000_000_000
        return ExecutionMetadata(
            durationMs: ms,
            frameworkVersion: frameworkVersion,
            hardwareAcceleration: hardwareAcceleration
        )
    }

    /// Default metadata used when execution timing is not tracked.
    public static let empty = ExecutionMetadata(
        durationMs: 0,
        frameworkVersion: "unknown",
        hardwareAcceleration: .cpu
    )
}

// MARK: - Macore Error

/// Unified error type for all MacoreCLI operations.
/// Distinguishes between user errors, system errors, and protocol errors.
public enum MacoreError: Error, Codable, Equatable, Sendable {
    /// Invalid input from user (e.g. empty image, unsupported format)
    case invalidInput(String)
    /// System resource unavailable (e.g. no screen recording permission)
    case permissionDenied(String)
    /// Apple framework returned an unexpected result
    case frameworkError(String)
    /// The requested feature is not supported on this macOS version
    case unsupported(String)
    /// Operation timed out
    case timeout(String)
    /// Internal logic error (should not happen)
    case internalError(String)

    /// Human-readable description suitable for CLI output.
    public var localizedDescription: String {
        switch self {
        case .invalidInput(let msg):     return "Invalid input: \(msg)"
        case .permissionDenied(let msg): return "Permission denied: \(msg)"
        case .frameworkError(let msg):   return "Framework error: \(msg)"
        case .unsupported(let msg):      return "Unsupported: \(msg)"
        case .timeout(let msg):          return "Timeout: \(msg)"
        case .internalError(let msg):    return "Internal error: \(msg)"
        }
    }
}

// MARK: - Command Result

/// Unified result wrapper for ALL commands.
/// CLI and MCP handlers both return this type.
public struct CommandResult<T: Codable & Sendable>: Codable, Sendable {
    /// Whether the operation succeeded
    public let success: Bool
    /// The payload (nil on error)
    public let data: T?
    /// Error details (nil on success)
    public let error: MacoreError?
    /// Execution metadata (duration, hardware, etc.)
    public let metadata: ExecutionMetadata

    public init(
        success: Bool,
        data: T?,
        error: MacoreError?,
        metadata: ExecutionMetadata
    ) {
        self.success = success
        self.data = data
        self.error = error
        self.metadata = metadata
    }

    /// Create a success result with measured metadata.
    public static func success(_ data: T, metadata: ExecutionMetadata) -> CommandResult<T> {
        CommandResult(success: true, data: data, error: nil, metadata: metadata)
    }

    /// Create a success result with default metadata.
    /// Use when execution metadata is not tracked (e.g., synchronous utility methods).
    public static func success(_ data: T) -> CommandResult<T> {
        CommandResult(success: true, data: data, error: nil, metadata: .empty)
    }

    /// Create a failure result with measured metadata.
    public static func failure(_ error: MacoreError, metadata: ExecutionMetadata) -> CommandResult<T> {
        CommandResult(success: false, data: nil, error: error, metadata: metadata)
    }

    /// Create a failure result with default metadata.
    public static func failure(_ error: MacoreError) -> CommandResult<T> {
        CommandResult(success: false, data: nil, error: error, metadata: .empty)
    }
}
