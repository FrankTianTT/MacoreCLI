// MARK: - Metrics Tracker (Phase 4 Reserved)
//
// This file is scaffolding for the planned Phase 4 Benchmark feature.
// Currently no callers — will be wired into handlers once the
// benchmark reporting system is implemented.
// See README Roadmap: “Benchmark report (Cloud API vs MacoreCLI local NPU comparison)”

/// Tracks operation metrics: latency, success/failure counts.
/// Thread-safe via actor isolation.
public actor MetricsTracker {
    private var totalOperations: Int = 0
    private var totalFailures: Int = 0
    private var totalLatencyMs: Double = 0
    private var maxLatencyMs: Double = 0
    private var minLatencyMs: Double = .infinity

    public init() {}

    /// Record a completed operation.
    public func record(success: Bool, latencyMs: Double) {
        totalOperations += 1
        if !success { totalFailures += 1 }
        totalLatencyMs += latencyMs
        maxLatencyMs = max(maxLatencyMs, latencyMs)
        minLatencyMs = min(minLatencyMs, latencyMs)
    }

    /// Average latency in milliseconds.
    public var averageLatencyMs: Double {
        guard totalOperations > 0 else { return 0 }
        return totalLatencyMs / Double(totalOperations)
    }

    /// Success rate as a fraction (0.0–1.0).
    public var successRate: Double {
        guard totalOperations > 0 else { return 1.0 }
        return Double(totalOperations - totalFailures) / Double(totalOperations)
    }

    /// Snapshot of current metrics.
    public func snapshot() -> MetricsSnapshot {
        MetricsSnapshot(
            totalOperations: totalOperations,
            totalFailures: totalFailures,
            averageLatencyMs: averageLatencyMs,
            maxLatencyMs: maxLatencyMs == 0 ? 0 : maxLatencyMs,
            minLatencyMs: minLatencyMs == .infinity ? 0 : minLatencyMs,
            successRate: successRate
        )
    }

    /// Reset all counters.
    public func reset() {
        totalOperations = 0
        totalFailures = 0
        totalLatencyMs = 0
        maxLatencyMs = 0
        minLatencyMs = .infinity
    }
}

public struct MetricsSnapshot: Codable, Sendable {
    public let totalOperations: Int
    public let totalFailures: Int
    public let averageLatencyMs: Double
    public let maxLatencyMs: Double
    public let minLatencyMs: Double
    public let successRate: Double
}
