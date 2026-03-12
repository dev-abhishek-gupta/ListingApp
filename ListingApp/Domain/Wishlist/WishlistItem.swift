//
//  WishlistItem.swift
//  ListingApp
//

import Foundation

/// Domain entity representing a single item in the user's wishlist.
/// Carries only the minimal identity info needed for display + sync.
struct WishlistItem: Identifiable, Equatable, Hashable, Codable, Sendable {
    var id: String { itemId }
    let itemId: String
    let title: String
    let addedAt: Date
}
