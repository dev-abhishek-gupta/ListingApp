//
//  NetworkMonitor.swift
//  ListingApp
//

import Foundation
import Network

/// Wraps `NWPathMonitor` and exposes connectivity state as both an `@Observable` property
/// and an `AsyncStream<Bool>` for reactive consumers.
///
/// **Usage (Observable)**
/// ```swift
/// if networkMonitor.isConnected { ... }
/// ```
///
/// **Usage (stream)**
/// ```swift
/// for await isConnected in networkMonitor.connectivityStream {
///     if isConnected { await flushPendingEvents() }
/// }
/// ```
@Observable
@MainActor
final class NetworkMonitor {

    // MARK: - Observable state

    /// `true` when at least one viable network interface is available.
    private(set) var isConnected: Bool = false

    // MARK: - Private

    private let monitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "com.listingapp.networkmonitor", qos: .utility)

    // Backing storage for the AsyncStream.
    private var continuation: AsyncStream<Bool>.Continuation?

    // MARK: - Connectivity stream

    /// Yields `true`/`false` whenever connectivity status changes.
    /// The stream never finishes while `NetworkMonitor` is alive.
    nonisolated let connectivityStream: AsyncStream<Bool>

    // MARK: - Init / lifecycle

    init() {
        var capturedContinuation: AsyncStream<Bool>.Continuation?
        connectivityStream = AsyncStream<Bool> { continuation in
            capturedContinuation = continuation
        }
        // Assign on MainActor after init — safe because start() hasn't been called yet.
        Task { @MainActor in
            self.continuation = capturedContinuation
        }
    }

    /// Starts path monitoring. Call once from the app's composition root.
    func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isConnected = connected
                self.continuation?.yield(connected)
            }
        }
        monitor.start(queue: monitorQueue)
    }

    /// Stops monitoring and finishes the stream. Call on app termination.
    func stop() {
        monitor.cancel()
        continuation?.finish()
    }
}
