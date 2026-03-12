//
//  AppRoute.swift
//  ListingApp
//

import Foundation

/// All navigable destinations in the app.
/// `Hashable` conformance enables use with `NavigationPath`.
/// `Identifiable` conformance enables use as `.sheet(item:)` binding.
enum AppRoute: Hashable, Identifiable {
    case listing
    case itemDetail(id: String, title: String)
    case filter

    var id: String {
        switch self {
        case .listing:
            return "listing"
        case .itemDetail(let id, _):
            return "detail-\(id)"
        case .filter:
            return "filter"
        }
    }
}
