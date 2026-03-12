//
//  LayoutType.swift
//  ListingApp
//

import Foundation

/// Determines how items inside a section are laid out.
/// Derives from the `layoutHint` string provided by the data layer.
enum LayoutType: Hashable {
    case grid(columns: Int)
    case carousel
    case stacked

    nonisolated static func from(hint: String) -> LayoutType {
        switch hint.lowercased() {
        case "grid":     return .grid(columns: 2)
        case "carousel": return .carousel
        default:         return .stacked
        }
    }
}
