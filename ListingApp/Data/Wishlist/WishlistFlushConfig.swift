//
//  WishlistFlushConfig.swift
//  ListingApp
//

import Foundation

/// Tuning knobs for when the wishlist batch manager flushes pending events to the server.
///
/// Trigger conditions (whichever fires first):
/// 1. **Count threshold** — `batchSize` unsent events have accumulated.
/// 2. **Age threshold**   — `maxAge` seconds since the oldest un-flushed event.
/// 3. **Connectivity**    — network becomes available after an offline period.
/// 4. **Termination**     — app is about to be killed (background session upload).
///
/// Tune these values based on your product requirements:
/// - High-frequency apps (social, shopping): smaller `batchSize` (3–5), shorter `maxAge` (15s)
/// - Low-frequency apps: larger batch (10–20), longer age (5m)
struct WishlistFlushConfig: Sendable {

    /// Flush when this many events accumulate regardless of elapsed time.
    /// Default: 5 events.
    let batchSize: Int

    /// Flush when this many seconds have passed since the first pending event,
    /// even if `batchSize` has not been reached.
    /// Default: 30 seconds.
    let maxAge: TimeInterval

    /// Default configuration suitable for most shopping apps.
    static var `default`: WishlistFlushConfig { WishlistFlushConfig(batchSize: 5, maxAge: 30) }

    /// Aggressive configuration for high-frequency interactions.
    static var aggressive: WishlistFlushConfig { WishlistFlushConfig(batchSize: 2, maxAge: 10) }

    /// Conservative configuration to minimise battery/bandwidth impact.
    static var conservative: WishlistFlushConfig { WishlistFlushConfig(batchSize: 20, maxAge: 300) }
}
