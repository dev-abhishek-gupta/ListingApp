//
//  ListingRouterProtocol.swift
//  ListingApp
//

import Foundation

/// Navigation operations available from the Listing module.
/// The Presenter calls these — it has no knowledge of `AppRouter` or `NavigationPath`.
protocol ListingRouterProtocol: AnyObject {
    func navigateToDetail(id: String, title: String)
    func presentFilter()
    func pop()
}
