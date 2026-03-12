//
//  NotificationRouter.swift
//  ListingApp
//

import Foundation

/// Translates a `NotificationPayload.targetScreen` string into the appropriate `AppRouter` navigation call.
/// Bridges the push notification system with the in-app routing layer.
@MainActor
final class NotificationRouter {

    private weak var appRouter: AppRouter?

    init(appRouter: AppRouter) {
        self.appRouter = appRouter
    }

    func route(_ payload: NotificationPayload) {
        switch payload.targetScreen {

        case "listing":
            // Navigate to the listing root, dismissing any existing stack
            appRouter?.popToRoot()

        case "itemDetail":
            guard
                let id = payload.data["itemId"],
                let title = payload.data["title"]
            else {
                print("[NotificationRouter] itemDetail payload missing itemId or title")
                return
            }
            appRouter?.push(.itemDetail(id: id, title: title))

        case "filter":
            appRouter?.present(.filter)

        default:
            print("[NotificationRouter] Unhandled targetScreen: '\(payload.targetScreen)'")
        }
    }
}
