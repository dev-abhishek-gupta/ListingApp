//
//  NotificationManager.swift
//  ListingApp
//

import UIKit
import UserNotifications

/// Concrete `UNUserNotificationCenter` wrapper.
/// Requests permission, registers with APNs, and dispatches incoming payloads.
final class NotificationManager: NotificationManagerProtocol {

    // MARK: - Permission

    func requestPermission() async {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .badge, .sound])

            if granted {
                await MainActor.run {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            } else {
                print("[NotificationManager] User denied push notification permission.")
            }
        } catch {
            print("[NotificationManager] Permission request failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Foreground

    func handleForeground(_ payload: NotificationPayload) {
        print("[NotificationManager] Foreground notification — type: \(payload.type), screen: \(payload.targetScreen)")
        // Broadcast internally so any subscriber (e.g. a badge counter) can react
        NotificationCenter.default.post(
            name: .pushNotificationReceived,
            object: nil,
            userInfo: ["payload": payload]
        )
    }

    // MARK: - Background / Silent

    func handleBackground(_ payload: NotificationPayload) {
        print("[NotificationManager] Background notification — type: \(payload.type), screen: \(payload.targetScreen)")
        // Trigger background refresh logic here (e.g. prefetch data)
    }
}

// MARK: - Notification name

extension Notification.Name {
    static let pushNotificationReceived = Notification.Name("com.listingapp.pushNotificationReceived")
}
