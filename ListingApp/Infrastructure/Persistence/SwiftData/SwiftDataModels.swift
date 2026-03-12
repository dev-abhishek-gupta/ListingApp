//
//  SwiftDataModels.swift
//  ListingApp
//

import Foundation
import SwiftData

// MARK: - Cached section

/// Persists a snapshot of one API section for offline display.
/// Items are stored as JSON so adding/removing fields on `ListingItem` needs no migration.
@Model
final class SDCachedSection {
    @Attribute(.unique) var id: String
    var header: String
    var footer: String
    var layoutHint: String
    var isInitiallyExpanded: Bool
    /// JSON-encoded `[CodableListingItem]` — avoids a relationship entity for simplicity.
    var itemsJSON: Data
    var cachedAt: Date

    init(id: String,
         header: String,
         footer: String,
         layoutHint: String,
         isInitiallyExpanded: Bool,
         itemsJSON: Data,
         cachedAt: Date = Date()) {
        self.id = id
        self.header = header
        self.footer = footer
        self.layoutHint = layoutHint
        self.isInitiallyExpanded = isInitiallyExpanded
        self.itemsJSON = itemsJSON
        self.cachedAt = cachedAt
    }
}

// MARK: - Wishlist record

/// Represents one item the user has liked and added to their wishlist.
@Model
final class SDWishlistRecord {
    @Attribute(.unique) var itemId: String
    var title: String
    var addedAt: Date

    init(itemId: String, title: String, addedAt: Date = Date()) {
        self.itemId = itemId
        self.title = title
        self.addedAt = addedAt
    }
}

// MARK: - Pending wishlist event

/// A like/unlike action that has not yet been sent to the server.
@Model
final class SDWishlistEvent {
    @Attribute(.unique) var eventId: String
    var itemId: String
    /// Raw value of `WishlistAction`: "like" or "unlike".
    var action: String
    var timestamp: Date
    var isSent: Bool

    init(eventId: String,
         itemId: String,
         action: String,
         timestamp: Date = Date(),
         isSent: Bool = false) {
        self.eventId = eventId
        self.itemId = itemId
        self.action = action
        self.timestamp = timestamp
        self.isSent = isSent
    }
}
