import Testing
@testable import MacoreFoundation

@Suite struct TaskSchedulerTests {
    @Test func runsAllOperationsConcurrently() async {
        let scheduler = TaskScheduler(maxConcurrency: 4)
        let count = 10
        let results = await scheduler.run(
            (0..<count).map { i in { i } }
        )
        #expect(results.count == count)
        #expect(results.sorted() == Array(0..<count))
    }

    @Test func filtersOutFailedOperations() async {
        let scheduler = TaskScheduler(maxConcurrency: 4)
        let results: [Int] = await scheduler.run([
            { 1 },
            { throw MacoreError.internalError("fail") },
            { 3 },
        ])
        #expect(results.count == 2)
        #expect(results.contains(1))
        #expect(results.contains(3))
    }

    @Test func respectsMaxConcurrency() async {
        let scheduler = TaskScheduler(maxConcurrency: 2)
        actor Counter {
            var current = 0
            var max = 0
            func enter() { current += 1; max = Swift.max(max, current) }
            func leave() { current -= 1 }
            func maxConcurrent() -> Int { max }
        }
        let counter = Counter()
        let results = await scheduler.run(
            (0..<8).map { i in {
                await counter.enter()
                try? await Task.sleep(for: .milliseconds(10))
                await counter.leave()
                return i
            } }
        )
        let max = await counter.maxConcurrent()
        #expect(results.count == 8)
        #expect(max <= 2)
    }
}

@Suite struct MetricsTrackerTests {
    @Test func tracksOperationsAndLatency() async {
        let tracker = MetricsTracker()
        await tracker.record(success: true, latencyMs: 10)
        await tracker.record(success: true, latencyMs: 20)
        await tracker.record(success: false, latencyMs: 30)

        let snapshot = await tracker.snapshot()
        #expect(snapshot.totalOperations == 3)
        #expect(snapshot.totalFailures == 1)
        #expect(snapshot.averageLatencyMs == 20.0)
        #expect(snapshot.maxLatencyMs == 30.0)
        #expect(snapshot.minLatencyMs == 10.0)
        #expect(snapshot.successRate == 2.0 / 3.0)
    }

    @Test func emptyTrackerHasDefaultValues() async {
        let tracker = MetricsTracker()
        let snapshot = await tracker.snapshot()
        #expect(snapshot.totalOperations == 0)
        #expect(snapshot.successRate == 1.0)
        #expect(snapshot.averageLatencyMs == 0)
    }
}
