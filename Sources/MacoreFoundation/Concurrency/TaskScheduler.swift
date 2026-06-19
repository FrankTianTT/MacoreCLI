import Foundation

// MARK: - Task Scheduler (Phase 4 Reserved)
//
// This file is scaffolding for the planned Phase 4 concurrency control feature.
// Currently no callers — will be wired once the AppConfig / MACORE_MAX_CONCURRENCY
// env var system is implemented. Has full test coverage via TaskSchedulerTests.
// See README: “MACORE_MAX_CONCURRENCY” (environment variable-driven app configuration)

/// Concurrent task scheduler using Swift Concurrency TaskGroup.
/// Batches operations to limit in-flight tasks to maxConcurrency (batch-and-wait).
public struct TaskScheduler: Sendable {
    private let maxConcurrency: Int

    public init(maxConcurrency: Int = ProcessInfo.processInfo.activeProcessorCount) {
        self.maxConcurrency = maxConcurrency
    }

    /// Execute an array of async operations with bounded concurrency.
    /// Returns results in completion order, filtering out `nil` results.
    public func run<T: Sendable>(
        _ operations: [@Sendable () async throws -> T]
    ) async -> [T] {
        await withTaskGroup(of: T?.self) { group in
            var results: [T] = []
            results.reserveCapacity(operations.count)

            var index = 0
            while index < operations.count {
                let batchEnd = min(index + maxConcurrency, operations.count)
                for i in index..<batchEnd {
                    let op = operations[i]
                    group.addTask {
                        try? await op()
                    }
                }
                // Drain the current batch before starting the next (batch-and-wait)
                for await result in group {
                    if let value = result {
                        results.append(value)
                    }
                }
                index = batchEnd
            }

            return results
        }
    }
}
