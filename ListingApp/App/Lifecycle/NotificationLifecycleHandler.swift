//
//  NotificationLifecycleHandler.swift
//  ListingApp
//

import UIKit
import UserNotifications

// MARK: - Handler

/// Owns all push-notification lifecycle concerns extracted from `AppDelegate`.
///
/// Injected with `NotificationManagerProtocol` and `AppRouter` after the SwiftUI
/// scene is ready (see `ListingAppApp.wireAppDelegate()`).
///
/// **SRP**: this class has exactly one reason to change — notification handling.
/// Adding analytics or deep-link handling never touches this file.
final class NotificationLifecycleHandler: AppLifecycleHandling {

    // MARK: - Dependencies (late-injected)

    /// Set by `ListingAppApp.wireAppDelegate()` once DI is ready.
    weak var notificationManager: (any NotificationManagerProtocol)?
    /// Set by `ListingAppApp.wireAppDelegate()` — weak because AppRouter is @MainActor.
    var appRouter: AppRouter?

    // MARK: - Launch

    func applicationDidFinishLaunching(
        _ application: UIApplication,
        options: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = nil  // coordinator sets itself as delegate
        return true
    }

    // MARK: - Remote notification registration

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let token = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        print("[NotificationLifecycleHandler] APNs token: \(token)")
        // Forward to your push service (e.g., Firebase, OneSignal) here.
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        print("[NotificationLifecycleHandler] APNs registration failed: \(error.localizedDescription)")
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        guard let payload = NotificationPayload(userInfo: userInfo) else {
            completionHandler(.noData)
            return
        }
        notificationManager?.handleBackground(payload)
        completionHandler(.newData)
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        guard let payload = NotificationPayload(userInfo: notification.request.content.userInfo) else {
            completionHandler([])
            return
        }
        notificationManager?.handleForeground(payload)
        completionHandler([.banner, .sound, .badge])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        defer { completionHandler() }
        guard let payload = NotificationPayload(userInfo: response.notification.request.content.userInfo),
              let router = appRouter else { return }
        Task { @MainActor in
            NotificationRouter(appRouter: router).route(payload)
        }
    }
}
