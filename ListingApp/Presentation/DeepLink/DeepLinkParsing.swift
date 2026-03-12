//
//  DeepLinkParsing.swift
//  ListingApp
//

import Foundation

// MARK: - Protocol (DIP boundary)

/// Converts a raw `URL` into a typed `DeepLink` result.
///
/// The protocol is the DIP boundary:
/// - `DeepLinkCoordinator` depends on `any DeepLinkParsing`, not on `DeepLinkParser`.
/// - Tests inject a `MockDeepLinkParser` that returns predetermined results.
/// - A future regex-based or table-driven parser can swap in without touching the coordinator.
protocol DeepLinkParsing {
    /// - Returns: A `Result` so callers can distinguish "unknown path" (recoverable)
    ///   from structural errors like malformed URLs (log and discard).
    func parse(_ url: URL) -> Result<DeepLink, DeepLinkError>
}

// MARK: - URL parsing helpers

/// Convenience wrapper over `URLComponents` used by concrete parsers.
/// Extracted here so multiple parser implementations can share it.
struct DeepLinkURLContext {

    let components: URLComponents
    /// Normalised path segments, stripping leading "/" and empty components.
    /// e.g. `/item/abc123` → `["item", "abc123"]`
    let pathSegments: [String]
    /// Query parameters as a `[String: String]` dictionary (percent-decoded).
    let queryParams: [String: String]

    init?(_ url: URL) {
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
            return nil
        }
        self.components = comps
        self.pathSegments = comps.path
            .split(separator: "/")
            .map(String.init)
            .filter { !$0.isEmpty }
        var params: [String: String] = [:]
        comps.queryItems?.forEach { item in
            if let value = item.value {
                params[item.name] = value
            }
        }
        self.queryParams = params
    }

    /// Convenience: required parameter — throws `DeepLinkError.missingRequiredParameter`.
    func require(_ key: String, path: String) throws -> String {
        guard let value = queryParams[key], !value.isEmpty else {
            throw DeepLinkError.missingRequiredParameter(key, path: path)
        }
        return value
    }

    /// Convenience: optional parameter — returns `nil` if absent.
    func optional(_ key: String) -> String? {
        guard let value = queryParams[key], !value.isEmpty else { return nil }
        return value
    }
}
