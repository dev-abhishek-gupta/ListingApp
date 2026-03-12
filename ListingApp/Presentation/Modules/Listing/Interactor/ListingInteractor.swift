//
//  ListingInteractor.swift
//  ListingApp
//

import Foundation

/// Implements `ListingInteractorProtocol`.
///
/// **Offline strategy**
/// `fetchSections()` tries the network first. On `NetworkError` it falls back to the
/// local cache and sets `fromCache: true`. If the cache is also empty, the original
/// error is re-thrown. Subsequent pages are never cached (only page 1 is stored).
///
/// **Pagination mapping**
/// Domain `ListingPage` / `CarouselPage` → presentation `SectionPage` / `CarouselSectionPage`.
/// The Presenter never sees raw domain types.
final class ListingInteractor: ListingInteractorProtocol {

    private let fetchListingsUseCase: any FetchListingsUseCaseProtocol
    private let persistence: any PersistenceProviding

    init(fetchListingsUseCase: any FetchListingsUseCaseProtocol,
         persistence: any PersistenceProviding) {
        self.fetchListingsUseCase = fetchListingsUseCase
        self.persistence = persistence
    }

    // MARK: - Initial fetch (network → cache fallback)

    func fetchSections() async throws -> SectionPage {
        let likedIds = (try? await persistence.fetchWishlistItemIds()) ?? []
        do {
            let page = try await fetchListingsUseCase.execute()
            try? await persistence.saveSections(page.sections) // best-effort
            return makeSectionPage(from: page, likedIds: likedIds, fromCache: false)
        } catch is NetworkError {
            if let cached = try await persistence.fetchCachedSections(), !cached.isEmpty {
                let fakeFirstPage = ListingPage(sections: cached, nextPageToken: nil)
                return makeSectionPage(from: fakeFirstPage, likedIds: likedIds, fromCache: true)
            }
            throw ListingInteractorError.offlineAndNoCache
        }
    }

    // MARK: - Refresh (force network)

    func refreshSections() async throws -> SectionPage {
        let likedIds = (try? await persistence.fetchWishlistItemIds()) ?? []
        let page = try await fetchListingsUseCase.execute()
        try? await persistence.saveSections(page.sections)
        return makeSectionPage(from: page, likedIds: likedIds, fromCache: false)
    }

    // MARK: - Vertical pagination

    func fetchNextSectionPage(token: String) async throws -> SectionPage {
        let likedIds = (try? await persistence.fetchWishlistItemIds()) ?? []
        let page = try await fetchListingsUseCase.executeNextPage(token: token)
        return makeSectionPage(from: page, likedIds: likedIds, fromCache: false)
    }

    // MARK: - Carousel pagination

    func fetchCarouselPage(sectionId: String, token: String) async throws -> CarouselSectionPage {
        let likedIds = (try? await persistence.fetchWishlistItemIds()) ?? []
        let page = try await fetchListingsUseCase.executeCarouselPage(sectionId: sectionId, token: token)
        return CarouselSectionPage(
            sectionId: page.sectionId,
            items: page.items.map { ItemViewModel.from($0, likedIds: likedIds) },
            nextPageToken: page.nextPageToken
        )
    }

    // MARK: - Wishlist

    func fetchWishlistItemIds() async throws -> Set<String> {
        try await persistence.fetchWishlistItemIds()
    }

    // MARK: - Helpers

    private func makeSectionPage(from page: ListingPage,
                                  likedIds: Set<String>,
                                  fromCache: Bool) -> SectionPage {
        SectionPage(
            sections: page.sections.map { SectionViewModel.from($0, likedIds: likedIds) },
            nextPageToken: page.nextPageToken,
            fromCache: fromCache
        )
    }
}

// MARK: - Errors

enum ListingInteractorError: LocalizedError {
    case offlineAndNoCache

    var errorDescription: String? {
        "You're offline and there's no cached data available. Connect to the internet and try again."
    }
}
