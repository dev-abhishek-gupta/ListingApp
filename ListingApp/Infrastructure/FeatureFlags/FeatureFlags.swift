//
//  FeatureFlags.swift
//  ListingApp
//

import Foundation

/// Reads feature toggles from `FeatureFlags.plist` at first access.
/// Falls back to safe defaults when the plist is absent.
struct FeatureFlags {
    let isCarouselEnabled: Bool
    let isGridEnabled: Bool
    let isNetworkLoggingEnabled: Bool

    /// Which local persistence engine to use for offline cache and wishlist storage.
    ///
    /// Set to `"swiftData"` (default) or `"coreData"` in `FeatureFlags.plist`.
    /// Switching the string value is all that's needed to change the entire storage backend.
    let persistenceBackend: PersistenceBackend

    static let current: FeatureFlags = {
        guard
            let url = Bundle.main.url(forResource: "FeatureFlags", withExtension: "plist"),
            let dict = NSDictionary(contentsOf: url) as? [String: Any]
        else {
            return FeatureFlags(
                isCarouselEnabled: true,
                isGridEnabled: true,
                isNetworkLoggingEnabled: true,
                persistenceBackend: .swiftData
            )
        }
        let backendRaw = dict["persistenceBackend"] as? String ?? "swiftData"
        return FeatureFlags(
            isCarouselEnabled: dict["isCarouselEnabled"] as? Bool ?? true,
            isGridEnabled: dict["isGridEnabled"] as? Bool ?? true,
            isNetworkLoggingEnabled: dict["isNetworkLoggingEnabled"] as? Bool ?? true,
            persistenceBackend: PersistenceBackend(rawValue: backendRaw) ?? .swiftData
        )
    }()
}
