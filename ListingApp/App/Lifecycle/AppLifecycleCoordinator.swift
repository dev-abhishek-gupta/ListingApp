//
//  AppLifecycleCoordinator.swift
//  ListingApp
//

import UIKit
import UserNotifications

// MARK: - Coordinator

/// Composite that fans out every `UIApplicationDelegate` /
/// `UNUserNotificationCenterDelegate` event to a registered list of handlers.
///
/// **Why a coordinator instead of subclassing?**
/// - Composition > Inheritance: handlers are independent and can be added/removed
///   at runtime (e.g., disable analytics handler in unit tests).
/// - OCP: adding a new SDK = `coordinator.add(MySDKHandler())`; zero changes here.
/// - DIP: `AppDelegate` only knows about `AppLifecycleCoordinator`, never about
///   concrete handler types.
///
/// **Completion-handler fan-out strategy**
/// - For `didReceiveRemoteNotification`: use `UIBackgroundFetchResult.merge(_:_:)` to
///   combine results from all handlers before calling the system completion handler.
/// - For `willPresent` notifications: union all `UNNotificationPresentationOptions`.
/// - For `didReceive` response: call system completion after all handlers finish.
///
/// **Why `NSObject`?**
/// `UNUserNotificationCenterDelegate` inherits `NSObjectProtocol`. Conforming to any
/// `NSObjectProtocol` in Swift requires the class to inherit `NSObject` — the runtime
/// implementation of `isKind(of:)`, `responds(to:)`, etc. lives there.
final class AppLifecycleCoordinator: NSObject {

    // MARK: - Stored handlers

    private var handlers: [any AppLifecycleHandling] = []

    // MARK: - Registration

    /// Add a handler. Call this once per handler during app setup (before launch completes).
    func add(_ handler: any AppLifecycleHandling) {
        handlers.append(handler)
    }
}

// MARK: - UIApplicationDelegate forwarding

extension AppLifecycleCoordinator {

    @discardableResult
    func applicationDidFinishLaunching(
        _ application: UIApplication,
        options: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // All handlers must return true for launch to succeed
        handlers.reduce(true) { result, handler in
            handler.applicationDidFinishLaunching(application, options: options) && result
        }
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        handlers.forEach { $0.applicationDidBecomeActive(application) }
    }

    func applicationWillResignActive(_ application: UIApplication) {
        handlers.forEach { $0.applicationWillResignActive(application) }
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        handlers.forEach { $0.applicationDidEnterBackground(application) }
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        handlers.forEach { $0.applicationWillEnterForeground(application) }
    }

    func applicationWillTerminate(_ application: UIApplication) {
        handlers.forEach { $0.applicationWillTerminate(application) }
    }

    // MARK: Background URL session

    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        handlers.forEach {
            $0.application(application,
                           handleEventsForBackgroundURLSession: identifier,
                           completionHandler: completionHandler)
        }
    }

    // MARK: URL / Universal Link opening
    // Custom-scheme URLs are handled by SwiftUI's `.onOpenURL` modifier — no
    // `application(_:open:options:)` forwarding needed (deprecated iOS 26+).

    /// Forwards `NSUserActivity` continuations (Universal Links, Handoff, Spotlight).
    /// Returns `true` if any handler consumed the activity.
    @discardableResult
    func application(
        _ application: UIApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([any UIUserActivityRestoring]?) -> Void
    ) -> Bool {
        handlers.reduce(false) { consumed, handler in
            handler.application(application, continue: userActivity,
                                restorationHandler: restorationHandler) || consumed
        }
    }

    // MARK: Remote notification registration

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        handlers.forEach {
            $0.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
        }
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        handlers.forEach {
            $0.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
        }
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        guard !handlers.isEmpty else { completionHandler(.noData); return }

        let group = DispatchGroup()
        var results: [UIBackgroundFetchResult] = []
        let lock = NSLock()

        for handler in handlers {
            group.enter()
            handler.application(application, didReceiveRemoteNotification: userInfo) { result in
                lock.withLock { results.append(result) }
                group.leave()
            }
        }

        group.notify(queue: .main) {
            completionHandler(results.merged())
        }
    }
}

// MARK: - UNUserNotificationCenterDelegate forwarding

extension AppLifecycleCoordinator: UNUserNotificationCenterDelegate {

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        guard !handlers.isEmpty else { completionHandler([]); return }

        let group = DispatchGroup()
        var combinedOptions: UNNotificationPresentationOptions = []
        let lock = NSLock()

        for handler in handlers {
            group.enter()
            handler.userNotificationCenter(center, willPresent: notification) { options in
                lock.withLock { combinedOptions.formUnion(options) }
                group.leave()
            }
        }

        group.notify(queue: .main) {
            completionHandler(combinedOptions)
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        guard !handlers.isEmpty else { completionHandler(); return }

        let group = DispatchGroup()

        for handler in handlers {
            group.enter()
            handler.userNotificationCenter(center, didReceive: response) {
                group.leave()
            }
        }

        group.notify(queue: .main, execute: completionHandler)
    }
}

// MARK: - UIBackgroundFetchResult merging

private extension Array where Element == UIBackgroundFetchResult {
    /// Reduces multiple handler results into a single value the OS cares about.
    /// Priority: newData > failed > noData
    func merged() -> UIBackgroundFetchResult {
        if contains(.newData) { return .newData }
        if contains(.failed)  { return .failed }
        return .noData
    }
}
