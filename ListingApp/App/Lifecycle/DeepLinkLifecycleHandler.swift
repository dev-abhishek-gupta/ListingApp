//
//  DeepLinkLifecycleHandler.swift
//  ListingApp
//

import UIKit

// MARK: - Handler

/// Bridges `UIApplicationDelegate` URL/Activity callbacks into `DeepLinkCoordinator`.
///
/// **SRP**: this class has exactly one job — receive OS-level URL events and
/// forward them to the coordinator. It knows nothing about parsing or routing.
///
/// **Custom-scheme URLs** (`listingapp://`)
/// These no longer go through `application(_:open:options:)` (deprecated iOS 26+).
/// SwiftUI's `.onOpenURL` modifier in `ListingAppApp` handles them and calls
/// `coordinator.open(_:)` directly. No handler method needed here.
///
/// **Universal Links** (`https://listingapp.com/…`)
/// Delivered via `application(_:continue:userActivity:)`, which is NOT deprecated.
/// Handled here and forwarded to the coordinator.
///
/// **Threading note**
/// All `UIApplicationDelegate` methods are guaranteed main-thread by UIKit.
/// `DeepLinkCoordinator` is `@MainActor`. We use `MainActor.assumeIsolated` to
/// call `@MainActor` methods synchronously from the already-main-thread delegate
/// callbacks — avoiding the async Task + semaphore pattern that would deadlock
/// by blocking the main thread waiting for a main-actor task.
final class DeepLinkLifecycleHandler: AppLifecycleHandling {

    // MARK: - Dependencies (late-injected)

    /// Set by `ListingAppApp.wireAppDelegate()` once `AppRouter` is available.
    var coordinator: DeepLinkCoordinator?

    // MARK: - AppLifecycleHandling — Universal Links

    @discardableResult
    func application(
        _ application: UIApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([any UIUserActivityRestoring]?) -> Void
    ) -> Bool {
        guard let coordinator else {
            print("[DeepLinkLifecycleHandler] Coordinator not wired. Dropping NSUserActivity.")
            return false
        }
        // UIApplicationDelegate callbacks are guaranteed main-thread.
        // MainActor.assumeIsolated lets us call @MainActor methods synchronously
        // without any async dispatch or semaphore — no deadlock possible.
        return MainActor.assumeIsolated {
            coordinator.continueActivity(userActivity)
        }
    }

    // MARK: - Wiring hook

    /// Called by `ListingAppApp.wireAppDelegate()` once the coordinator is built
    /// and the NavigationStack is ready.
    func coordinatorDidBecomeAvailable(_ coordinator: DeepLinkCoordinator) {
        self.coordinator = coordinator
    }
}
