//
//  DeepLinkHandling.swift
//  ListingApp
//

import Foundation

// MARK: - Protocol (DIP boundary)

/// Acts on a fully-resolved `DeepLink` by triggering the appropriate navigation.
///
/// `DeepLinkCoordinator` depends on this abstraction — it never references
/// `DeepLinkRouter` (the concrete type) directly. This means:
/// - Tests inject a `MockDeepLinkHandler` that records which links were handled.
/// - A future "deep link to web fallback" handler can be substituted for A/B testing.
/// - Auth-gated routing (redirect to login before routing) can be wrapped here
///   without touching `DeepLinkCoordinator`.
@MainActor
protocol DeepLinkHandling: AnyObject {
    func handle(_ deepLink: DeepLink)
}
