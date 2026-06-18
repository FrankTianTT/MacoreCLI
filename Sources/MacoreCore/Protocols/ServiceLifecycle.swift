public protocol ServiceLifecycle: Sendable {
    func warmUp() async throws
    func healthCheck() async -> Bool
    func shutdown() async
}

public extension ServiceLifecycle {
    func shutdown() async {}
}
