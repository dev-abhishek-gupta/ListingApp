//
//  BackgroundSessionLifecycleHandler.swift
//  ListingApp
//

import UIKit

/// Handles the two lifecycle events related to background URLSession uploads:
///
/// 1. `application(_:handleEventsForBackgroundURLSession:completionHandler:)`
///    Stores the system completion handler so the `BackgroundSessionManager`
///    can call it after all pending transfers complete.
///
/// 2. `applicationWillTerminate` — Triggers a background upload of any unsent
///    wishlist events so they're delivered even after the process is killed.
///
/// **Why a separate handler?**
/// Following the OCP / SRP pattern established by `AppLifecycleCoordinator`:
/// adding this handler is a one-line change in `AppDelegate.init()`.
/// No other handler or `AppDelegate` method is modified.
final class BackgroundSessionLifecycleHandler: AppLifecycleHandling {

    /// Injected by `ListingAppApp.wireAppDelegate()` after assembly.
    var batchManager: WishlistBatchManager?
    var backgroundSessionManager: BackgroundSessionManager?

    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        guard identifier == BackgroundSessionManager.sessionIdentifier else { return }
        backgroundSessionManager?.setBackgroundCompletionHandler(completionHandler)
    }

    func applicationWillTerminate(_ application: UIApplication) {
        // Flush any unsent events via the background URLSession.
        // The OS gives ~5 seconds for `applicationWillTerminate`; the background session
        // continues the upload asynchronously after the process exits.
        batchManager?.flushOnTermination()
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        // Attempt a regular flush while we still have background execution time.
        batchManager?.flushOnBackground()
    }
}
