//
//  AppDelegate.swift
//  ListingApp
//

import UIKit
import UserNotifications

// MARK: - AppDelegate (thin coordinator)

/// `AppDelegate` is a **pure coordinator** — it owns zero domain logic.
///
/// Every lifecycle concern is delegated to a registered `AppLifecycleHandling`
/// handler via `AppLifecycleCoordinator`. Adding a new SDK integration means:
///   1. Create `MySDKLifecycleHandler: AppLifecycleHandling`
///   2. `lifecycle.add(MySDKLifecycleHandler())`   ← only change here
///   3. `AppDelegate` itself is never modified again (OCP)
final class AppDelegate: NSObject, UIApplicationDelegate {

    // MARK: - Lifecycle coordinator

    let lifecycle = AppLifecycleCoordinator()

    // MARK: - Named handlers (exposed so ListingAppApp can wire late-injected deps)

    let notificationHandler = NotificationLifecycleHandler()
    let deepLinkHandler = DeepLinkLifecycleHandler()
    let backgroundSessionHandler = BackgroundSessionLifecycleHandler()

    // MARK: - Setup

    override init() {
        super.init()
        lifecycle.add(notificationHandler)
        lifecycle.add(deepLinkHandler)
        lifecycle.add(backgroundSessionHandler)
        // lifecycle.add(AnalyticsLifecycleHandler())
        // lifecycle.add(CrashReportingHandler())
    }

    // MARK: - UIApplicationDelegate — thin forwarding layer

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = lifecycle
        return lifecycle.applicationDidFinishLaunching(application, options: launchOptions)
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        lifecycle.applicationDidBecomeActive(application)
    }

    func applicationWillResignActive(_ application: UIApplication) {
        lifecycle.applicationWillResignActive(application)
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        lifecycle.applicationDidEnterBackground(application)
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        lifecycle.applicationWillEnterForeground(application)
    }

    func applicationWillTerminate(_ application: UIApplication) {
        lifecycle.applicationWillTerminate(application)
    }

    // MARK: Background URL session

    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        lifecycle.application(application,
                              handleEventsForBackgroundURLSession: identifier,
                              completionHandler: completionHandler)
    }

    // MARK: Remote notification registration

    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        lifecycle.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
    }

    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        lifecycle.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
    }

    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        lifecycle.application(application,
                              didReceiveRemoteNotification: userInfo,
                              fetchCompletionHandler: completionHandler)
    }

    // MARK: URL / Universal Link opening

    func application(_ application: UIApplication,
                     continue userActivity: NSUserActivity,
                     restorationHandler: @escaping ([any UIUserActivityRestoring]?) -> Void) -> Bool {
        lifecycle.application(application, continue: userActivity,
                              restorationHandler: restorationHandler)
    }
}
