//
//  PersistenceProviding.swift
//  ListingApp
//

import Foundation

/// Unified protocol for all local persistence operations.
///
/// **Design goals**
/// - One protocol, two implementations: `SwiftDataPersistenceProvider` and `CoreDataPersistenceProvider`.
/// - The active backend is selected at startup from `FeatureFlags.persistenceBackend` — zero
///   call-site changes when switching backends.
/// - All methods are `async throws` so both actor-isolated (SwiftData/`@ModelActor`) and
///   background-context (CoreData) implementations integrate naturally.
///
/// **Responsibilities**
/// - Listing cache     — store fetched sections so the app works offline
/// - Wishlist store    — persist which items the user has liked
/// - Wishlist events   — queue unsent like/unlike events for batch upload
protocol PersistenceProviding: AnyObject, Sendable {

    // MARK: Listing cache

    /// Persist an ordered array of sections to local storage, replacing any prior snapshot.
    func saveSections(_ sections: [ListingSection]) async throws

    /// Load the last cached sections, or `nil` if the cache is empty.
    func fetchCachedSections() async throws -> [ListingSection]?

    /// Wipe the section cache (e.g., after a successful pull-to-refresh).
    func clearSectionCache() async throws

    // MARK: Wishlist

    /// Returns the set of item IDs the user has liked locally.
    /// Used at startup to mark `ItemViewModel.isLiked` without a server round-trip.
    func fetchWishlistItemIds() async throws -> Set<String>

    /// Returns all wishlist items sorted by most recently added.
    func fetchAllWishlistItems() async throws -> [WishlistItem]

    /// Insert or update a wishlist record (idempotent).
    func upsertWishlistItem(_ item: WishlistItem) async throws

    /// Remove a wishlist record.
    func removeWishlistItem(itemId: String) async throws

    // MARK: Wishlist sync events

    /// Persist a pending sync event (like/unlike) that has not been sent to the server.
    func savePendingEvent(_ event: WishlistSyncEvent) async throws

    /// Fetch all events that have not yet been marked as sent.
    func fetchPendingEvents() async throws -> [WishlistSyncEvent]

    /// Delete events by their IDs after successful upload.
    func deleteEvents(ids: [String]) async throws
}
