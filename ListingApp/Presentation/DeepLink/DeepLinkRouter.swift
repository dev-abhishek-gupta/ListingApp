//
//  DeepLinkRouter.swift
//  ListingApp
//

import Foundation

// MARK: - Router

/// Translates a resolved `DeepLink` into `AppRouter` navigation calls.
///
/// **SRP**: the only job here is `DeepLink → AppRoute` mapping.
/// URL parsing is in `DeepLinkParser`; lifecycle bridging is in `DeepLinkLifecycleHandler`.
///
/// **Navigation strategy per case**
/// - `.listing`     → pop to root (avoids duplicate root screens in the stack)
/// - `.itemDetail`  → pop to root first, then push detail (canonical back-stack)
/// - `.filter`      → present as sheet (mirrors in-app behaviour)
/// - `.search`      → pop to root and push search (future route; logs for now)
/// - `.unknown`     → log and no-op (never crash the app for an unknown link)
@MainActor
final class DeepLinkRouter: DeepLinkHandling {

    // MARK: - Dependencies

    private weak var appRouter: AppRouter?

    // MARK: - Init

    init(appRouter: AppRouter) {
        self.appRouter = appRouter
    }

    // MARK: - DeepLinkHandling

    func handle(_ deepLink: DeepLink) {
        switch deepLink {

        case .listing:
            appRouter?.popToRoot()

        case .itemDetail(let id, let title, _):
            // Clear existing stack so Back returns to root, not an arbitrary mid-stack screen.
            appRouter?.popToRoot()
            appRouter?.push(.itemDetail(id: id, title: title))

        case .filter(_, _):
            // Dismiss any existing sheet first to avoid sheet-stacking.
            appRouter?.dismissSheet()
            appRouter?.present(.filter)

        case .search(let query):
            // Route is not yet in AppRoute — log intent, pop to root as fallback.
            // When the Search module is added, register `.search(query:)` in AppRoute
            // and replace this branch.
            appRouter?.popToRoot()
            print("[DeepLinkRouter] Search route not yet implemented. query='\(query)'")

        case .unknown(let rawPath):
            // Intentional no-op — valid URL that maps to no screen.
            // Report to analytics in a real app.
            print("[DeepLinkRouter] No route registered for path: '\(rawPath)'")
        }
    }
}
