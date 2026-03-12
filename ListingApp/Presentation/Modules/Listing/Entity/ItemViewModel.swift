//
//  ItemViewModel.swift
//  ListingApp
//

import Foundation

/// Screen-specific presentation model for a single listing item.
/// Mapped from the domain `ListingItem` by the Interactor.
///
/// `isLiked` is `var` because `ListingPresenter.toggleLike(item:)` mutates it
/// in-place for optimistic UI without a server round-trip.
struct ItemViewModel: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let imageURL: URL?
    let badge: String?
    /// Whether this item is currently in the user's local wishlist.
    /// Seeded from `PersistenceProviding.fetchWishlistItemIds()` on load;
    /// toggled optimistically by `ListingPresenter.toggleLike(item:)`.
    var isLiked: Bool

    nonisolated static func from(_ item: ListingItem, likedIds: Set<String> = []) -> ItemViewModel {
        ItemViewModel(
            id: item.id,
            title: item.title,
            subtitle: item.subtitle,
            imageURL: item.imageURL,
            badge: item.badge,
            isLiked: likedIds.contains(item.id)
        )
    }
}
