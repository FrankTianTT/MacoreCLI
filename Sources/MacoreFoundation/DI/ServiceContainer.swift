import Foundation

// MARK: - Internal Lock

/// Lightweight mutex wrapper. Uses NSLock (available on all macOS versions).
private final class Mutex: @unchecked Sendable {
    private let lock = NSLock()

    func withLock<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }
}

// MARK: - Registration Token

/// Opaque token returned by `register` — holds the type and a unique ID.
/// Pass to `resolve` for type-safe service lookup.
public struct RegistrationToken<T>: Sendable {
    fileprivate let id: Int
    fileprivate init(id: Int) { self.id = id }
}

// MARK: - Service Container

/// Lightweight dependency injection container. Zero third-party dependencies.
///
/// Services are registered with a factory closure and resolved via a token.
/// Thread-safe via NSLock.
///
/// Usage:
/// ```swift
/// let container = ServiceContainer()
/// let token = container.register(OCRServiceProtocol.self) { _ in VisionOCRService() }
/// let ocr = container.resolve(token)  // type-safe: returns OCRServiceProtocol
/// ```
public final class ServiceContainer: @unchecked Sendable {
    private var factories: [Int: (ServiceContainer) -> Any] = [:]
    private var singletons: [Int: Any] = [:]
    private var nextId = 0
    private let mutex = Mutex()

    public init() {}

    /// Register a factory for a protocol type.
    /// Returns a token for later resolution. Each call creates a new registration.
    @discardableResult
    public func register<T>(
        _ type: T.Type = T.self,
        factory: @escaping @Sendable (ServiceContainer) -> T
    ) -> RegistrationToken<T> {
        mutex.withLock {
            let id = nextId
            nextId += 1
            factories[id] = factory
            return RegistrationToken<T>(id: id)
        }
    }

    /// Register a singleton factory. The factory is called once;
    /// subsequent `resolve()` calls return the cached instance.
    @discardableResult
    public func registerSingleton<T>(
        _ type: T.Type = T.self,
        factory: @escaping @Sendable (ServiceContainer) -> T
    ) -> RegistrationToken<T> {
        mutex.withLock {
            let id = nextId
            nextId += 1
            factories[id] = { [weak self] container in
                if let existing = self?.singletons[id] as? T {
                    return existing
                }
                let instance = factory(container)
                self?.singletons[id] = instance
                return instance
            }
            return RegistrationToken<T>(id: id)
        }
    }

    /// Resolve a service using the token returned from `register`.
    public func resolve<T>(_ token: RegistrationToken<T>) -> T {
        mutex.withLock {
            guard let factory = factories[token.id] else {
                fatalError(
                    """
                    Registration token \(token.id) has no factory.
                    This indicates a logic error: the token may be from a different container.
                    """
                )
            }
            guard let instance = factory(self) as? T else {
                fatalError(
                    """
                    Type mismatch for token \(token.id).
                    Expected '\(String(describing: T.self))' but factory returned a different type.
                    """
                )
            }
            return instance
        }
    }

}
