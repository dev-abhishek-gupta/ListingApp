//
//  DeepLink.swift
//  ListingApp
//

import Foundation

// MARK: - Typed deep link destinations

/// Every navigable deep link destination in the app.
///
/// **Design rule**: `DeepLink` mirrors `AppRoute` in intent but is URL-sourced.
/// The mapping `DeepLink → AppRoute` lives exclusively in `DeepLinkRouter`,
/// keeping URL-parsing concerns out of the navigation layer.
///
/// **Supported URL formats**
///
/// Custom scheme  →  `listingapp://<path>?<params>`
/// Universal Link →  `https://listingapp.com/<path>?<params>`
///
/// | DeepLink case           | Custom scheme URL                                      |
/// |-------------------------|--------------------------------------------------------|
/// | .listing                | listingapp://listing                                   |
/// | .itemDetail             | listingapp://item/abc123?title=iPhone&category=phones  |
/// | .filter                 | listingapp://filter?category=electronics&sort=newest   |
/// | .search                 | listingapp://search?q=wireless+headphones              |
/// | .unknown                | listingapp://unrecognised-path  (graceful fallback)    |
enum DeepLink: Equatable {

    /// Root listing screen — pops to root.
    case listing

    /// Item detail screen.
    /// - Parameters:
    ///   - id: Unique item identifier (required).
    ///   - title: Display title used for navigation bar (required).
    ///   - category: Optional category slug for analytics / breadcrumb.
    case itemDetail(id: String, title: String, category: String?)

    /// Filter/sort sheet.
    /// - Parameters:
    ///   - category: Pre-selected category filter (optional).
    ///   - sort: Pre-selected sort order (optional).
    case filter(category: String?, sort: SortOrder?)

    /// Search results screen.
    /// - Parameters:
    ///   - query: Pre-filled search query (required).
    case search(query: String)

    /// Received a parseable URL but no registered handler matched the path.
    /// Stored for analytics / logging — never navigated to.
    case unknown(rawPath: String)
}

// MARK: - SortOrder

extension DeepLink {

    /// Typed sort order values that arrive as query-parameter strings.
    enum SortOrder: String, CaseIterable {
        case priceAsc  = "price_asc"
        case priceDesc = "price_desc"
        case newest    = "newest"
    }
}

// MARK: - DeepLinkError

/// Structured errors produced during URL parsing.
///
/// `DeepLinkError` is intentionally separate from `NetworkError` — URL routing
/// failures are a presentation-layer concern, not a network concern.
enum DeepLinkError: Error, LocalizedError {

    /// URL scheme is neither the custom scheme nor the Universal Link domain.
    case unsupportedScheme(String)

    /// URL could not be decomposed into `URLComponents`.
    case malformedURL(URL)

    /// A required query parameter was absent from the URL.
    case missingRequiredParameter(String, path: String)

    /// The path exists but no handler is registered for it.
    case unrecognizedPath(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedScheme(let s):
            return "Unsupported URL scheme: '\(s)'"
        case .malformedURL(let url):
            return "Malformed deep link URL: \(url.absoluteString)"
        case .missingRequiredParameter(let param, let path):
            return "Missing required parameter '\(param)' for path '\(path)'"
        case .unrecognizedPath(let path):
            return "No deep link handler registered for path '\(path)'"
        }
    }
}
