//
//  ListingItem.swift
//  ListingApp
//

import Foundation

/// Pure domain entity for a single listing item.
/// Zero framework dependencies — safe to test in isolation.
struct ListingItem: Identifiable, Equatable, Codable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let imageURL: URL?
    let badge: String?
    let sectionID: String
}

/// Pure domain entity for a listing section.
struct ListingSection: Identifiable, Equatable, Sendable {
    let id: String
    let header: String
    let items: [ListingItem]
    let footer: String
    /// Rendering hint passed from the API/data source: "grid", "carousel", or "stacked".
    let layoutHint: String
    /// Whether the section renders expanded on first display.
    /// Controlled by the API — defaults to `true` so existing callers are unaffected.
    var isInitiallyExpanded: Bool = true
    /// Pagination cursor for loading more items within this section (carousel).
    /// `nil` means this is the only/last page of items.
    let carouselNextPageToken: String?

    nonisolated init(id: String, header: String, items: [ListingItem], footer: String,
                     layoutHint: String, isInitiallyExpanded: Bool = true,
                     carouselNextPageToken: String? = nil) {
        self.id = id
        self.header = header
        self.items = items
        self.footer = footer
        self.layoutHint = layoutHint
        self.isInitiallyExpanded = isInitiallyExpanded
        self.carouselNextPageToken = carouselNextPageToken
    }
}
