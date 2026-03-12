//
//  SectionViewModel.swift
//  ListingApp
//

import Foundation

/// Screen-specific presentation model for a listing section.
/// Carries pre-resolved `LayoutType` and all pagination state so the View is a
/// pure projection with no logic of its own.
struct SectionViewModel: Identifiable, Hashable {
    let id: String
    let header: String
    /// `var` so both like toggles and carousel page appends can mutate items in-place.
    var items: [ItemViewModel]
    let footer: String
    let layout: LayoutType
    /// Whether this section is currently expanded; toggled by the Presenter.
    var isExpanded: Bool
    /// Carousel-specific pagination state. `.notApplicable` for non-carousel sections.
    var carouselPagination: CarouselPaginationState

    nonisolated static func from(_ section: ListingSection, likedIds: Set<String> = []) -> SectionViewModel {
        // Derive initial carousel pagination state from the domain model.
        let carouselState: CarouselPaginationState
        if section.layoutHint.lowercased() == "carousel",
           let token = section.carouselNextPageToken {
            carouselState = .hasMore(nextToken: token)
        } else if section.layoutHint.lowercased() == "carousel" {
            carouselState = .exhausted
        } else {
            carouselState = .notApplicable
        }

        return SectionViewModel(
            id: section.id,
            header: section.header,
            items: section.items.map { ItemViewModel.from($0, likedIds: likedIds) },
            footer: section.footer,
            layout: LayoutType.from(hint: section.layoutHint),
            isExpanded: section.isInitiallyExpanded,
            carouselPagination: carouselState
        )
    }
}
