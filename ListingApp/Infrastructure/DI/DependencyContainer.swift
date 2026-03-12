//
//  DependencyContainer.swift
//  ListingApp
//

import Foundation

// MARK: - Protocol

protocol DependencyContaining {
    func register<T>(_ type: T.Type, factory: @escaping () -> T)
    func resolve<T>(_ type: T.Type) -> T
}

// MARK: - Implementation

/// Protocol-based dependency injection container.
/// Thread-safe via `NSLock`.
/// Only used at the composition root (`AppAssembler`) — never injected into business logic.
final class DependencyContainer: DependencyContaining {

    private var factories: [ObjectIdentifier: () -> Any] = [:]
    private let lock = NSLock()

    // MARK: - Registration

    func register<T>(_ type: T.Type, factory: @escaping () -> T) {
        lock.withLock {
            factories[ObjectIdentifier(type)] = factory
        }
    }

    // MARK: - Resolution

    func resolve<T>(_ type: T.Type) -> T {
        // Fetch the factory under the lock, then execute it OUTSIDE the lock.
        // NSLock is non-reentrant — if a factory calls resolve() for its own dependencies
        // (nested resolve), it would deadlock trying to re-acquire the same lock.
        var factory: (() -> Any)?
        lock.withLock {
            factory = factories[ObjectIdentifier(type)]
        }
        guard let factory, let instance = factory() as? T else {
            fatalError("DependencyContainer: No registration found for \(T.self). Did you forget to register it in AppAssembler?")
        }
        return instance
    }
}
