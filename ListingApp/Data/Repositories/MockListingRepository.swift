//
//  MockListingRepository.swift
//  ListingApp
//

import Foundation

/// Mock repository returning static paginated data after simulated network latency.
/// Swap with a real `NetworkListingRepository` without touching Domain or Presentation layers.
final class MockListingRepository: ListingRepositoryProtocol {

    // MARK: - Initial fetch

    func fetchSections() async throws -> ListingPage {
        try await Task.sleep(nanoseconds: 600_000_000)  // 0.6 s
        return ListingMockData.page1
    }

    // MARK: - Vertical pagination

    func fetchSectionsNextPage(token: String) async throws -> ListingPage {
        try await Task.sleep(nanoseconds: 400_000_000)  // 0.4 s
        guard let page = ListingMockData.sectionPage(for: token) else {
            throw ListingRepositoryError.invalidPaginationToken(token)
        }
        return page
    }

    // MARK: - Carousel pagination

    func fetchCarouselNextPage(sectionId: String, token: String) async throws -> CarouselPage {
        try await Task.sleep(nanoseconds: 300_000_000)  // 0.3 s
        guard let page = ListingMockData.carouselPage(sectionId: sectionId, token: token) else {
            throw ListingRepositoryError.invalidPaginationToken(token)
        }
        return page
    }

    // MARK: - Item detail

    func fetchItem(id: String) async throws -> ListingItem {
        try await Task.sleep(nanoseconds: 200_000_000)
        let allItems = [ListingMockData.page1, ListingMockData.page2, ListingMockData.page3]
            .flatMap(\.sections)
            .flatMap(\.items)
        guard let item = allItems.first(where: { $0.id == id }) else {
            throw ListingRepositoryError.notFound(id: id)
        }
        return item
    }
}

// MARK: - Errors

enum ListingRepositoryError: Error, LocalizedError {
    case notFound(id: String)
    case invalidPaginationToken(String)

    var errorDescription: String? {
        switch self {
        case .notFound(let id):
            return "Item '\(id)' was not found."
        case .invalidPaginationToken(let token):
            return "Unrecognised pagination token '\(token)'."
        }
    }
}
