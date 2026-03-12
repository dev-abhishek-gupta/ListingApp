//
//  ListingInteractorProtocol.swift
//  ListingApp
//

import Foundation

/// Pure async operations that the Presenter calls.
/// The Interactor owns fetching, domain→ViewModel mapping, offline cache, and
/// pagination orchestration. The Presenter never touches raw domain entities.
protocol ListingInteractorProtocol: AnyObject {

    // MARK: Initial / refresh

    /// First load — network with offline-cache fallback.
    /// Returns `fromCache: true` when the network is unavailable.
    func fetchSections() async throws -> SectionPage

    /// Pull-to-refresh — always goes to the network; updates cache on success.
    func refreshSections() async throws -> SectionPage

    // MARK: Vertical pagination

    /// Load the next page of sections using `token` from the previous `SectionPage`.
    func fetchNextSectionPage(token: String) async throws -> SectionPage

    // MARK: Horizontal (carousel) pagination

    /// Load the next page of items for a specific carousel section.
    func fetchCarouselPage(sectionId: String, token: String) async throws -> CarouselSectionPage

    // MARK: Wishlist

    /// Return the set of item IDs currently in the local wishlist.
    /// Used to seed `ItemViewModel.isLiked` on load without a server round-trip.
    func fetchWishlistItemIds() async throws -> Set<String>
}
