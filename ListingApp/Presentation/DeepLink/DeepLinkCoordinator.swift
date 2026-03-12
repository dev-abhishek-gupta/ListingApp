//
//  DeepLinkCoordinator.swift
//  ListingApp
//

import Foundation

// MARK: - Coordinator

/// Orchestrates the full deep link pipeline: receive URL → parse → route.
///
/// **Responsibilities (SRP)**
/// 1. Accept raw URLs from both entry points (custom scheme + Universal Link).
/// 2. Delegate parsing to `DeepLinkParsing`.
/// 3. Delegate navigation to `DeepLinkHandling`.
/// 4. Buffer a pending link during cold start (app not yet ready to navigate).
///
/// **Cold-start problem**
/// When the app launches via a deep link, `UIApplicationDelegate` fires before
/// SwiftUI's `NavigationStack` is mounted. Calling `AppRouter.push()` at that
/// point is silently dropped — the path array exists but the view hierarchy isn't
/// ready. Solution:
///   - Store the first link as `pendingDeepLink`.
///   - `ListingAppApp` calls `markReady()` from `.onAppear` → drains the queue.
///
/// **Only the last pending link is kept** (iOS behaviour: only the most recent
/// cold-start URL is honoured; earlier ones are stale).
///
/// **Thread safety**: `@MainActor` — all mutation and AppRouter calls stay on the
/// main thread. `UIApplicationDelegate` methods are already main-thread; lifecycle
/// handlers dispatch to MainActor before calling this coordinator.
@MainActor
final class DeepLinkCoordinator {

    // MARK: - Dependencies

    private let parser: any DeepLinkParsing
    private let handler: any DeepLinkHandling

    // MARK: - State

    /// Buffered link received before the app was ready to navigate.
    private var pendingDeepLink: DeepLink?
    /// `true` once the root view has appeared and navigation is safe.
    private(set) var isReady = false

    // MARK: - Init

    init(parser: any DeepLinkParsing, handler: any DeepLinkHandling) {
        self.parser = parser
        self.handler = handler
    }

    // MARK: - Entry points

    /// Called for custom URL scheme (`listingapp://…`) and Universal Links
    /// (`https://listingapp.com/…`) from `DeepLinkLifecycleHandler`.
    ///
    /// - Returns: `true` if the URL was recognised and will be (or is being) routed.
    @discardableResult
    func open(_ url: URL) -> Bool {
        let result = parser.parse(url)

        switch result {
        case .success(let deepLink):
            // .unknown is parsed successfully but has no registered handler —
            // still return true so UIApplicationDelegate doesn't pass the URL elsewhere.
            route(deepLink)
            return deepLink != .unknown(rawPath: resolveRawPath(from: url))

        case .failure(let error):
            // Structural errors (malformed URL, unsupported scheme) — don't consume.
            print("[DeepLinkCoordinator] Parse error: \(error.localizedDescription)")
            return false
        }
    }

    /// Called for Universal Links via `NSUserActivity` (e.g. Safari handoff, Spotlight).
    ///
    /// - Returns: `true` if the activity contained a recognised web URL.
    @discardableResult
    func continueActivity(_ userActivity: NSUserActivity) -> Bool {
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb,
              let url = userActivity.webpageURL else {
            return false
        }
        return open(url)
    }

    // MARK: - Readiness

    /// Call from `ListingAppApp` inside `.onAppear` once the NavigationStack
    /// is mounted and safe to receive navigation commands.
    func markReady() {
        guard !isReady else { return }
        isReady = true
        drainPending()
    }

    // MARK: - Private routing

    private func route(_ deepLink: DeepLink) {
        guard isReady else {
            // Buffer — only the most recent cold-start link is kept.
            pendingDeepLink = deepLink
            return
        }
        handler.handle(deepLink)
    }

    private func drainPending() {
        guard let link = pendingDeepLink else { return }
        pendingDeepLink = nil
        handler.handle(link)
    }

    /// Extracts the raw path string for `.unknown` comparison without re-parsing.
    private func resolveRawPath(from url: URL) -> String {
        if url.scheme != "https" {
            return url.host ?? ""
        }
        return url.pathComponents.dropFirst().first ?? ""
    }
}
