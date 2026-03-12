//
//  PaginationState.swift
//  ListingApp
//

import Foundation

// MARK: - Vertical pagination state

/// Tracks the state of loading additional section pages (scroll-to-bottom pagination).
enum VerticalPaginationState: Equatable {
    /// Not currently loading; there may or may not be more pages.
    case idle
    /// A background prefetch is in-flight (no loading UI shown yet — data should arrive
    /// before the user reaches the bottom).
    case prefetching
    /// User has reached the bottom; visible spinner is shown while waiting for the response.
    case loading
    /// All pages have been fetched; no more data.
    case exhausted
    /// Last page fetch failed; show an inline retry button.
    case error(message: String)

    var isInFlight: Bool {
        switch self {
        case .prefetching, .loading: return true
        default: return false
        }
    }
}

// MARK: - Carousel (horizontal) pagination state

/// Tracks the state of loading additional items within a single carousel section.
enum CarouselPaginationState: Hashable {
    /// Section is not a carousel, or carousel has no more items.
    case notApplicable
    /// There are more items; `nextToken` is the cursor for the next fetch.
    case hasMore(nextToken: String)
    /// Background prefetch in-flight (no loader shown yet).
    case prefetching(nextToken: String)
    /// User scrolled to the end; visible loader is shown.
    case loading
    /// All carousel items have been loaded.
    case exhausted
    /// Last carousel fetch failed.
    case error(message: String)

    var nextToken: String? {
        switch self {
        case .hasMore(let t), .prefetching(let t): return t
        default: return nil
        }
    }

    var isInFlight: Bool {
        switch self {
        case .prefetching, .loading: return true
        default: return false
        }
    }
}

// MARK: - Presentation-layer paged results

/// Presentation-layer equivalent of `ListingPage`. Returned by the Interactor so
/// the Presenter never has to touch domain entities directly.
struct SectionPage: Equatable {
    let sections: [SectionViewModel]
    let nextPageToken: String?
    let fromCache: Bool

    var hasMore: Bool { nextPageToken != nil }
}

/// Presentation-layer equivalent of `CarouselPage`.
struct CarouselSectionPage: Equatable {
    let sectionId: String
    let items: [ItemViewModel]
    let nextPageToken: String?

    var hasMore: Bool { nextPageToken != nil }
}
