//
//  WishlistBatchManager.swift
//  ListingApp
//

import Foundation

/// Collects like/unlike events, applies local persistence immediately, and
/// flushes them to the server when any trigger fires:
///
///   1. **Count trigger**   — `config.batchSize` unsent events accumulated
///   2. **Timer trigger**   — `config.maxAge` seconds elapsed since first pending event
///   3. **Network trigger** — connectivity restored after offline period
///   4. **Termination**     — `applicationWillTerminate` calls `flushOnTermination()`
///
/// **Optimistic UI contract**
/// The caller (Presenter) flips `ItemViewModel.isLiked` immediately without waiting
/// for this class. `WishlistBatchManager` is purely responsible for durability + sync.
///
/// **Observable state**
/// `pendingCount` and `lastSyncError` are observable so a debug overlay or settings
/// screen can surface sync status without coupling to the manager's internals.
@Observable
@MainActor
final class WishlistBatchManager {

    // MARK: - Observable state

    private(set) var pendingCount: Int = 0
    private(set) var isSyncing: Bool = false
    private(set) var lastSyncDate: Date?
    private(set) var lastSyncError: Error?

    // MARK: - Dependencies

    private let persistence: any PersistenceProviding
    private let syncService: WishlistSyncService
    private let networkMonitor: NetworkMonitor
    private let config: WishlistFlushConfig
    private let logger: any AppLogging

    // MARK: - Private timers / tasks

    private var flushTimer: Timer?
    private var connectivityObserverTask: Task<Void, Never>?

    // MARK: - Init

    init(persistence: any PersistenceProviding,
         syncService: WishlistSyncService,
         networkMonitor: NetworkMonitor,
         config: WishlistFlushConfig,
         logger: any AppLogging) {
        self.persistence = persistence
        self.syncService = syncService
        self.networkMonitor = networkMonitor
        self.config = config
        self.logger = logger

        loadPendingCount()
        startConnectivityObserver()
    }

    // MARK: - Public API

    /// Record a "like" event for an item.
    /// Persists immediately, then evaluates flush triggers.
    func recordLike(itemId: String, title: String) async {
        do {
            let event = WishlistSyncEvent(itemId: itemId, action: .like)
            try await persistence.savePendingEvent(event)
            try await persistence.upsertWishlistItem(
                WishlistItem(itemId: itemId, title: title, addedAt: Date())
            )
            pendingCount += 1
            logger.debug("WishlistBatchManager: queued like for \(itemId)")
            await flushIfNeeded()
        } catch {
            logger.debug("WishlistBatchManager: recordLike failed — \(error)")
        }
    }

    /// Record an "unlike" event for an item.
    func recordUnlike(itemId: String) async {
        do {
            let event = WishlistSyncEvent(itemId: itemId, action: .unlike)
            try await persistence.savePendingEvent(event)
            try await persistence.removeWishlistItem(itemId: itemId)
            pendingCount += 1
            logger.debug("WishlistBatchManager: queued unlike for \(itemId)")
            await flushIfNeeded()
        } catch {
            logger.debug("WishlistBatchManager: recordUnlike failed — \(error)")
        }
    }

    /// Called from `applicationWillTerminate` — enqueues a background URLSession upload.
    /// The OS will deliver the payload even after the process is killed.
    func flushOnTermination() {
        syncService.uploadPendingEventsInBackground()
        cancelFlushTimer()
    }

    /// Called when the app enters the background — attempt a regular flush while we
    /// still have background execution time.
    func flushOnBackground() {
        guard networkMonitor.isConnected else { return }
        Task { await flush() }
    }

    // MARK: - Private

    private func loadPendingCount() {
        Task {
            do {
                let events = try await persistence.fetchPendingEvents()
                pendingCount = events.count
            } catch {
                logger.debug("WishlistBatchManager: could not load pending count — \(error)")
            }
        }
    }

    private func flushIfNeeded() async {
        if pendingCount >= config.batchSize {
            if networkMonitor.isConnected {
                await flush()
            }
            // If offline, the connectivity observer will flush when network returns.
        } else {
            // Below threshold — start/keep the age timer ticking.
            scheduleFlushTimerIfNeeded()
        }
    }

    private func flush() async {
        guard !isSyncing, networkMonitor.isConnected else { return }
        cancelFlushTimer()

        isSyncing = true
        defer { isSyncing = false }

        do {
            let events = try await persistence.fetchPendingEvents()
            guard !events.isEmpty else {
                pendingCount = 0
                return
            }
            try await syncService.upload(events: events)
            try await persistence.deleteEvents(ids: events.map(\.id))
            pendingCount = 0
            lastSyncDate = Date()
            lastSyncError = nil
            logger.debug("WishlistBatchManager: flush succeeded (\(events.count) events)")
        } catch {
            lastSyncError = error
            logger.debug("WishlistBatchManager: flush failed — \(error)")
            // Re-schedule so we retry after maxAge
            scheduleFlushTimerIfNeeded()
        }
    }

    private func scheduleFlushTimerIfNeeded() {
        guard flushTimer == nil else { return }
        flushTimer = Timer.scheduledTimer(
            withTimeInterval: config.maxAge,
            repeats: false
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.networkMonitor.isConnected else { return }
                await self.flush()
            }
        }
    }

    private func cancelFlushTimer() {
        flushTimer?.invalidate()
        flushTimer = nil
    }

    // MARK: - Connectivity observer

    /// Watches `NetworkMonitor.connectivityStream` and triggers a flush whenever the
    /// device comes back online and there are pending events.
    private func startConnectivityObserver() {
        connectivityObserverTask = Task { [weak self] in
            guard let self else { return }
            for await isConnected in self.networkMonitor.connectivityStream {
                if isConnected {
                    await MainActor.run { [weak self] in
                        guard let self, self.pendingCount > 0 else { return }
                        Task { await self.flush() }
                    }
                }
            }
        }
    }
}
