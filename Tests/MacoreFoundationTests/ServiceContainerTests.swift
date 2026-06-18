import Testing
@testable import MacoreFoundation

// MARK: - Test Protocols for DI

protocol TestServiceA: Sendable {
    func value() -> String
}

protocol TestServiceB: Sendable {
    func number() -> Int
}

final class TestServiceImplA: TestServiceA {
    func value() -> String { "A" }
}

final class TestServiceImplB: TestServiceB {
    func number() -> Int { 42 }
}

// MARK: - ServiceContainer Tests

@Suite struct ServiceContainerTests {
    @Test func resolvesRegisteredService() {
        let container = ServiceContainer()
        let token = container.register(TestServiceA.self) { _ in TestServiceImplA() }
        let resolved = container.resolve(token)
        #expect(resolved.value() == "A")
    }

    @Test func resolvesMultipleServices() {
        let container = ServiceContainer()
        let tokenA = container.register(TestServiceA.self) { _ in TestServiceImplA() }
        let tokenB = container.register(TestServiceB.self) { _ in TestServiceImplB() }
        let a = container.resolve(tokenA)
        let b = container.resolve(tokenB)
        #expect(a.value() == "A")
        #expect(b.number() == 42)
    }

    @Test func singletonReturnsSameInstance() {
        final class Counter: @unchecked Sendable {
            var count = 0
        }
        let counter = Counter()
        let container = ServiceContainer()
        let token = container.registerSingleton(TestServiceA.self) { _ in
            counter.count += 1
            return TestServiceImplA()
        }
        let first = container.resolve(token)
        let second = container.resolve(token)
        _ = first
        _ = second
        #expect(counter.count == 1)
    }

}

// MARK: - OutputFormatter Tests

@Suite struct OutputFormatterTests {
    struct TestData: Codable {
        let name: String
        let count: Int
    }

    @Test func jsonFormatterProducesPrettyJSON() throws {
        let formatter = JSONOutputFormatter()
        let result = try formatter.format(TestData(name: "test", count: 42))
        #expect(result.contains("\"name\""))
        #expect(result.contains("\"test\""))
        #expect(result.contains("\"count\""))
        #expect(result.contains("42"))
    }

    @Test func jsonFormatterContentType() {
        #expect(JSONOutputFormatter().contentType == "application/json")
    }
}
