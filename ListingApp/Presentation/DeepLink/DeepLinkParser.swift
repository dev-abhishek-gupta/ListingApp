//
//  DeepLinkParser.swift
//  ListingApp
//

import Foundation

// MARK: - Concrete parser

/// Parses both custom URL scheme and Universal Link (HTTPS) URLs into typed `DeepLink` values.
///
/// **Supported schemes**
/// - Custom scheme: `listingapp://`
/// - Universal Link: `https://listingapp.com` (configurable via `universalLinkHost`)
///
/// **Path → handler registry (OCP)**
/// Route handlers are stored in a dictionary keyed by the first path segment.
/// Adding a new route = add one entry to `routeHandlers` — no switch-case branching.
///
/// **Parameter extraction**
/// All parameters pass through `DeepLinkURLContext`, which percent-decodes values
/// and exposes `require(_:path:)` / `optional(_:)` helpers to make missing-param
/// errors explicit and structured.
final class DeepLinkParser: DeepLinkParsing {

    // MARK: - Configuration

    private let customScheme: String
    private let universalLinkHost: String

    // MARK: - Route handler registry

    /// Signature: `(DeepLinkURLContext) throws -> DeepLink`
    /// Throws `DeepLinkError.missingRequiredParameter` when a required param is absent.
    private typealias RouteHandler = (DeepLinkURLContext) throws -> DeepLink

    private lazy var routeHandlers: [String: RouteHandler] = [
        "listing": { _ in .listing },

        "item": { ctx in
            // Path: /item/{id}  e.g. listingapp://item/abc123?title=iPhone&category=phones
            guard let id = ctx.pathSegments[safe: 1], !id.isEmpty else {
                throw DeepLinkError.missingRequiredParameter("id", path: "item")
            }
            let title    = try ctx.require("title", path: "item")
            let category = ctx.optional("category")
            return .itemDetail(id: id, title: title, category: category)
        },

        "filter": { ctx in
            // Path: /filter  e.g. listingapp://filter?category=electronics&sort=price_asc
            let category = ctx.optional("category")
            let sort     = ctx.optional("sort").flatMap(DeepLink.SortOrder.init(rawValue:))
            return .filter(category: category, sort: sort)
        },

        "search": { ctx in
            // Path: /search  e.g. listingapp://search?q=wireless+headphones
            let query = try ctx.require("q", path: "search")
            return .search(query: query)
        }
    ]

    // MARK: - Init

    init(
        customScheme: String = "listingapp",
        universalLinkHost: String = "listingapp.com"
    ) {
        self.customScheme = customScheme
        self.universalLinkHost = universalLinkHost
    }

    // MARK: - DeepLinkParsing

    func parse(_ url: URL) -> Result<DeepLink, DeepLinkError> {
        // 1. Validate scheme
        guard isSupported(url) else {
            let scheme = url.scheme ?? "<nil>"
            return .failure(.unsupportedScheme(scheme))
        }

        // 2. Build URL context (handles malformed URLs)
        guard let context = DeepLinkURLContext(url) else {
            return .failure(.malformedURL(url))
        }

        // 3. Determine the route key
        //    Custom scheme: listingapp://item/… → host = "item"
        //    Universal Link: https://listingapp.com/item/… → first path segment = "item"
        let routeKey = resolveRouteKey(from: url, context: context)

        // 4. Look up handler
        guard let handler = routeHandlers[routeKey] else {
            // Not a hard error — return .unknown so the coordinator can log it
            // and analytics can track unregistered paths.
            return .success(.unknown(rawPath: routeKey))
        }

        // 5. Execute handler — wraps parameter-extraction errors
        do {
            let deepLink = try handler(context)
            return .success(deepLink)
        } catch let error as DeepLinkError {
            return .failure(error)
        } catch {
            return .failure(.malformedURL(url))
        }
    }

    // MARK: - Private helpers

    private func isSupported(_ url: URL) -> Bool {
        if url.scheme == customScheme { return true }
        if url.scheme == "https", url.host == universalLinkHost { return true }
        return false
    }

    /// For custom scheme the "path" is encoded in the host component.
    /// `listingapp://item/abc123` → scheme=listingapp, host=item, path=/abc123
    /// `https://listingapp.com/item/abc123` → host=listingapp.com, path=/item/abc123
    private func resolveRouteKey(from url: URL, context: DeepLinkURLContext) -> String {
        if url.scheme == customScheme {
            return url.host ?? context.pathSegments.first ?? ""
        }
        return context.pathSegments.first ?? ""
    }
}

// MARK: - Collection safe subscript

private extension Array {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
