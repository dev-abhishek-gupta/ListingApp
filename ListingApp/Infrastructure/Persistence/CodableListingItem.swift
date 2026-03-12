//
//  CodableListingItem.swift
//  ListingApp
//

import Foundation

/// Thin `Codable` wrapper used to JSON-encode/decode `ListingItem` for storage.
/// `ListingItem.imageURL` is stored as an optional string to survive `nil` URLs.
///
/// Kept in a dedicated file (not alongside `@Model` classes) to prevent
/// Swift 6 global actor inference from leaking `@MainActor` onto this struct.
struct CodableListingItem: Codable {
    let id: String
    let title: String
    let subtitle: String
    let imageURLString: String?
    let badge: String?
    let sectionID: String

    nonisolated init(from item: ListingItem) {
        id = item.id
        title = item.title
        subtitle = item.subtitle
        imageURLString = item.imageURL?.absoluteString
        badge = item.badge
        sectionID = item.sectionID
    }

    nonisolated var toListingItem: ListingItem {
        ListingItem(
            id: id,
            title: title,
            subtitle: subtitle,
            imageURL: imageURLString.flatMap(URL.init(string:)),
            badge: badge,
            sectionID: sectionID
        )
    }
}
