//
//  ListingViewState.swift
//  ListingApp
//

import Foundation

// MARK: - Top-level view state

/// The single source of truth for what the Listing screen renders.
///
/// **State machine:**
/// ```
///  (init) → .loading
///               ↓ success        ↓ failure
///          .loaded(model)     .error(message)
///               ↓ pull-to-refresh / retry
///          .loading  (loop)
/// ```
enum ListingViewState: Equatable {

    /// Initial load or pull-to-refresh in progress.
    case loading

    /// Data successfully fetched and ready to display.
    /// `ListingModel` is mutable so expand/collapse, like toggles, and pagination
    /// all update in-place without replacing the entire state.
    case loaded(ListingModel)

    /// Full-screen error (initial fetch failed).
    case error(message: String)
}

// MARK: - ListingModel

/// Presentation-layer snapshot of the listing data.
///
/// Extends naturally: adding `totalCount`, `appliedFilters`, or pagination cursors
/// never changes the `ListingViewState.loaded` case signature.
struct ListingModel: Equatable {
    var sections: [SectionViewModel]

    // MARK: Vertical pagination

    /// Cursor for the next page of sections; `nil` means all pages have been loaded.
    var nextPageToken: String?
    /// Current state of the vertical (scroll-to-bottom) pagination flow.
    var verticalPagination: VerticalPaginationState

    // MARK: Convenience

    var hasMorePages: Bool { nextPageToken != nil }

    init(sections: [SectionViewModel],
         nextPageToken: String? = nil,
         verticalPagination: VerticalPaginationState = .idle) {
        self.sections = sections
        self.nextPageToken = nextPageToken
        self.verticalPagination = verticalPagination
    }
}
