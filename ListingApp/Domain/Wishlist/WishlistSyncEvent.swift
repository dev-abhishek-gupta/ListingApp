//
//  WishlistSyncEvent.swift
//  ListingApp
//

import Foundation

/// The action the user performed on a wishlist item.
enum WishlistAction: String, Codable, Sendable {
    case like   = "like"
    case unlike = "unlike"
}

/// A single pending like/unlike event that has not yet been confirmed by the server.
///
/// Events are persisted locally and flushed in batches to the API.
/// The `id` is used to de-duplicate and delete events after successful upload.
struct WishlistSyncEvent: Identifiable, Equatable, Codable, Sendable {
    let id: String
    let itemId: String
    let action: WishlistAction
    let timestamp: Date

    nonisolated init(id: String = UUID().uuidString,
                     itemId: String,
                     action: WishlistAction,
                     timestamp: Date = Date()) {
        self.id = id
        self.itemId = itemId
        self.action = action
        self.timestamp = timestamp
    }
}
