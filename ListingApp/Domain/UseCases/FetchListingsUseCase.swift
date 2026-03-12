//
//  FetchListingsUseCase.swift
//  ListingApp
//

import Foundation

// MARK: - Protocol

protocol FetchListingsUseCaseProtocol: Sendable {
    /// Initial / refresh fetch — returns the first page plus a pagination cursor.
    func execute() async throws -> ListingPage
    /// Fetch the next page of sections.
    func executeNextPage(token: String) async throws -> ListingPage
    /// Fetch the next page of items for a carousel section.
    func executeCarouselPage(sectionId: String, token: String) async throws -> CarouselPage
}

// MARK: - Implementation

/// Orchestrates fetching listing sections from the repository.
/// Business logic for ordering, filtering, or enrichment would live here.
final class FetchListingsUseCase: FetchListingsUseCaseProtocol {

    private let repository: any ListingRepositoryProtocol

    init(repository: any ListingRepositoryProtocol) {
        self.repository = repository
    }

    func execute() async throws -> ListingPage {
        try await repository.fetchSections()
    }

    func executeNextPage(token: String) async throws -> ListingPage {
        try await repository.fetchSectionsNextPage(token: token)
    }

    func executeCarouselPage(sectionId: String, token: String) async throws -> CarouselPage {
        try await repository.fetchCarouselNextPage(sectionId: sectionId, token: token)
    }
}
