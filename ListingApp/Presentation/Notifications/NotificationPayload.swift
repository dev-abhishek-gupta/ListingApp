//
//  NotificationPayload.swift
//  ListingApp
//

import Foundation

/// Strongly-typed representation of a push notification payload.
/// Decoded from the raw `[AnyHashable: Any]` userInfo dictionary.
///
/// Expected payload structure:
/// ```json
/// {
///   "type": "normal" | "silent",
///   "targetScreen": "listing" | "itemDetail" | "filter",
///   "itemId": "...",      // optional, for itemDetail
///   "title": "..."        // optional, for itemDetail
/// }
/// ```
struct NotificationPayload: Sendable {
    let type: NotificationType
    let targetScreen: String
    let data: [String: String]

    enum NotificationType: String {
        case normal
        case silent
        case unknown
    }

    init?(userInfo: [AnyHashable: Any]) {
        guard let targetScreen = userInfo["targetScreen"] as? String else {
            return nil
        }
        self.targetScreen = targetScreen
        self.type = NotificationType(rawValue: (userInfo["type"] as? String) ?? "") ?? .unknown

        var data: [String: String] = [:]
        for (key, value) in userInfo {
            guard let strKey = key as? String,
                  let strValue = value as? String,
                  strKey != "type",
                  strKey != "targetScreen"
            else { continue }
            data[strKey] = strValue
        }
        self.data = data
    }
}
