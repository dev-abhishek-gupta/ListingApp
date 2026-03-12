//
//  AppLifecycleHandling.swift
//  ListingApp
//

import UIKit
import UserNotifications

// MARK: - Protocol

/// Defines the subset of `UIApplicationDelegate` + `UNUserNotificationCenterDelegate`
/// events that lifecycle handlers may care about.
///
/// **SOLID alignment**
/// - SRP   : Each conformer handles exactly one domain (notifications, analytics, deep links, …)
/// - OCP   : New SDKs/integrations = new handler; `AppDelegate` never changes.
/// - LSP   : All handlers are interchangeable through this protocol.
/// - ISP   : Every method has a default no-op implementation — conformers only override what they need.
/// - DIP   : `AppLifecycleCoordinator` depends on this abstraction, not any concrete type.
protocol AppLifecycleHandling: AnyObject {

    // MARK: App launch / termination

    /// Called from `application(_:didFinishLaunchingWithOptions:)`.
    /// Return `false` only if your handler wants to abort launch (rare).
    func applicationDidFinishLaunching(
        _ application: UIApplication,
        options: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool

    func applicationDidBecomeActive(_ application: UIApplication)
    func applicationWillResignActive(_ application: UIApplication)
    func applicationDidEnterBackground(_ application: UIApplication)
    func applicationWillEnterForeground(_ application: UIApplication)
    func applicationWillTerminate(_ application: UIApplication)

    // MARK: Remote notification registration

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    )

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    )

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    )

    // MARK: Background URL session

    /// Called when the app is re-launched (or woken) because a background URLSession
    /// task completed. Store the `completionHandler` and call it after all processing.
    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    )

    // MARK: URL / Universal Link opening

    /// Universal Links and Handoff via `NSUserActivity`.
    /// Custom-scheme URLs are handled via SwiftUI's `.onOpenURL` modifier instead
    /// of `application(_:open:options:)` (deprecated iOS 26+).
    /// Returns `true` if the handler consumed the activity.
    @discardableResult
    func application(
        _ application: UIApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([any UIUserActivityRestoring]?) -> Void
    ) -> Bool

    // MARK: UNUserNotificationCenterDelegate forwarding

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    )

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    )
}

// MARK: - Default no-op implementations (ISP)

extension AppLifecycleHandling {

    func applicationDidFinishLaunching(
        _ application: UIApplication,
        options: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool { return true }

    func applicationDidBecomeActive(_ application: UIApplication) {}
    func applicationWillResignActive(_ application: UIApplication) {}
    func applicationDidEnterBackground(_ application: UIApplication) {}
    func applicationWillEnterForeground(_ application: UIApplication) {}
    func applicationWillTerminate(_ application: UIApplication) {}

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {}

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {}

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) { completionHandler(.noData) }

    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) { completionHandler() }

    func application(
        _ application: UIApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([any UIUserActivityRestoring]?) -> Void
    ) -> Bool { return false }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) { completionHandler([]) }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) { completionHandler() }
}
