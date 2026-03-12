//
//  ListingRepositoryProtocol.swift
//  ListingApp
//

import Foundation

/// Repository abstraction owned by the Domain layer.
/// Concrete implementations live in the Data layer, injected via DI.
protocol ListingRepositoryProtocol: Sendable {

    // MARK: Initial / refresh load
    func fetchSections() async throws -> ListingPage

    // MARK: Vertical pagination
    /// Fetch the next page of sections using the cursor from the previous `ListingPage`.
    func fetchSectionsNextPage(token: String) async throws -> ListingPage

    // MARK: Horizontal (carousel) pagination
    /// Fetch the next page of items for a specific carousel section.
    func fetchCarouselNextPage(sectionId: String, token: String) async throws -> CarouselPage

    // MARK: Item detail
    func fetchItem(id: String) async throws -> ListingItem
}
