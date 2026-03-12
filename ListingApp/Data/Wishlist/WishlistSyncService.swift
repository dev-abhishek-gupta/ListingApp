//
//  WishlistSyncService.swift
//  ListingApp
//

import Foundation

/// Handles all network I/O for the wishlist:
///   - Regular batch upload of pending events
///   - Background session upload when the app is about to be killed
///   - Full server ↔ local sync (called by background tasks or on foreground)
///
/// **Single Responsibility**: networking only. State management (pending counts,
/// retry logic) lives in `WishlistBatchManager`.
final class WishlistSyncService: Sendable {

    private let networkClient: any NetworkClientProtocol
    private let backgroundSessionManager: BackgroundSessionManager
    private let persistence: any PersistenceProviding
    private let logger: any AppLogging

    init(networkClient: any NetworkClientProtocol,
         backgroundSessionManager: BackgroundSessionManager,
         persistence: any PersistenceProviding,
         logger: any AppLogging) {
        self.networkClient = networkClient
        self.backgroundSessionManager = backgroundSessionManager
        self.persistence = persistence
        self.logger = logger
    }

    // MARK: - Foreground upload

    /// Upload `events` to the server via the regular foreground `NetworkClient`.
    /// Throws on non-recoverable errors; the batch manager handles retries.
    func upload(events: [WishlistSyncEvent]) async throws {
        guard !events.isEmpty else { return }
        let endpoint = BatchWishlistEndpoint(events: events)
        let _: BatchWishlistResponse = try await networkClient.request(endpoint, decoder: makeDecoder())
        logger.debug("WishlistSyncService: uploaded \(events.count) event(s)")
    }

    // MARK: - Background upload (app termination)

    /// Enqueue a background URLSession upload task for all pending events.
    /// Returns immediately — the OS transfers the data even after the app is killed.
    func uploadPendingEventsInBackground() {
        Task {
            do {
                let events = try await persistence.fetchPendingEvents()
                guard !events.isEmpty else { return }
                let url = try BatchWishlistEndpoint(events: events).asURLRequest().url!
                backgroundSessionManager.uploadEventsInBackground(events, to: url)
                logger.debug("WishlistSyncService: enqueued background upload for \(events.count) event(s)")
            } catch {
                logger.error("WishlistSyncService: background upload setup failed — \(error)")
            }
        }
    }

    // MARK: - Background sync (server ↔ local reconciliation)

    /// Fetches the authoritative wishlist from the server and reconciles it with local state.
    ///
    /// **Merge strategy**
    /// - Server items not in local wishlist → added locally (server wins for new devices).
    /// - Local items not in server wishlist → kept if there's a pending "like" event for them.
    /// - Items with a pending "unlike" event → not re-added from server (local intent wins).
    func syncWithServer() async throws {
        let endpoint = FetchServerWishlistEndpoint()

        let decoder = makeDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let response: ServerWishlistResponse = try await networkClient.request(endpoint, decoder: decoder)
        let pendingEvents = try await persistence.fetchPendingEvents()

        // Build a quick-lookup set of pending actions per itemId
        var pendingLikes   = Set<String>()
        var pendingUnlikes = Set<String>()
        for event in pendingEvents {
            switch event.action {
            case .like:   pendingLikes.insert(event.itemId)
            case .unlike: pendingUnlikes.insert(event.itemId)
            }
        }

        let localIds = try await persistence.fetchWishlistItemIds()

        for serverItem in response.items {
            // Skip if the user has a pending unlike — local intent takes priority
            guard !pendingUnlikes.contains(serverItem.itemId) else { continue }

            if !localIds.contains(serverItem.itemId) {
                // Server has it; we don't — add locally
                try await persistence.upsertWishlistItem(
                    WishlistItem(
                        itemId: serverItem.itemId,
                        title: serverItem.title,
                        addedAt: serverItem.addedAt
                    )
                )
            }
        }

        logger.info("WishlistSyncService: sync complete — server:\(response.items.count), local:\(localIds.count)")
    }

    // MARK: - Private

    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
