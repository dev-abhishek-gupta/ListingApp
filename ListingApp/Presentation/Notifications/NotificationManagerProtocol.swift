//
//  NotificationManagerProtocol.swift
//  ListingApp
//

import Foundation

/// Abstraction over `UNUserNotificationCenter` for testability and DI.
protocol NotificationManagerProtocol: AnyObject {
    /// Requests push notification permission and registers with APNs if granted.
    func requestPermission() async
    /// Called when a push notification arrives while the app is in the foreground.
    func handleForeground(_ payload: NotificationPayload)
    /// Called when a silent push or background notification is received.
    func handleBackground(_ payload: NotificationPayload)
}
