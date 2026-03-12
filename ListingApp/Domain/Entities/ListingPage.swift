//
//  ListingPage.swift
//  ListingApp
//

import Foundation

/// Paged response for a vertical section fetch.
/// `nextPageToken == nil` means this is the last page.
struct ListingPage: Equatable, Sendable {
    let sections: [ListingSection]
    let nextPageToken: String?

    var hasMore: Bool { nextPageToken != nil }

    /// Convenience: wrap a full fetch as a page with no next token.
    init(sections: [ListingSection], nextPageToken: String? = nil) {
        self.sections = sections
        self.nextPageToken = nextPageToken
    }
}

/// Paged response for items within a single carousel section.
struct CarouselPage: Equatable, Sendable {
    let sectionId: String
    let items: [ListingItem]
    let nextPageToken: String?

    var hasMore: Bool { nextPageToken != nil }
}
