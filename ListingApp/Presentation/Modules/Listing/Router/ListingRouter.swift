//
//  ListingRouter.swift
//  ListingApp
//

import Foundation

/// Translates module-level navigation intents into `AppRouter` calls.
/// Holds a weak reference to `AppRouter` to avoid retain cycles.
final class ListingRouter: ListingRouterProtocol {

    private weak var appRouter: AppRouter?

    init(appRouter: AppRouter) {
        self.appRouter = appRouter
    }

    func navigateToDetail(id: String, title: String) {
        appRouter?.push(.itemDetail(id: id, title: title))
    }

    func presentFilter() {
        appRouter?.present(.filter)
    }

    func pop() {
        appRouter?.pop()
    }
}
