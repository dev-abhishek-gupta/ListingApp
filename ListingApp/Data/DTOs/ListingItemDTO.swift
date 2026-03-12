//
//  ListingItemDTO.swift
//  ListingApp
//

import Foundation

/// Data Transfer Object for deserializing a listing item from JSON.
/// Decoupled from domain entities — mapping is explicit via `toDomain()`.
struct ListingItemDTO: Decodable {
    let id: String
    let title: String
    let subtitle: String
    let imageURL: String?
    let badge: String?
    let sectionID: String

    func toDomain() -> ListingItem {
        ListingItem(
            id: id,
            title: title,
            subtitle: subtitle,
            imageURL: imageURL.flatMap { URL(string: $0) },
            badge: badge,
            sectionID: sectionID
        )
    }
}

/// Data Transfer Object for deserializing a listing section from JSON.
struct ListingSectionDTO: Decodable {
    let id: String
    let header: String
    let items: [ListingItemDTO]
    let footer: String
    let layoutHint: String
    /// API field: `"isExpanded": true/false`. Omitting the field defaults to expanded.
    let isInitiallyExpanded: Bool?

    func toDomain() -> ListingSection {
        ListingSection(
            id: id,
            header: header,
            items: items.map { $0.toDomain() },
            footer: footer,
            layoutHint: layoutHint,
            isInitiallyExpanded: isInitiallyExpanded ?? true
        )
    }
}
