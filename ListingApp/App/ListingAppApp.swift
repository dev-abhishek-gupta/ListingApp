//
//  ListingAppApp.swift
//  ListingApp
//

import SwiftUI

@main
struct ListingAppApp: App {

    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    private let assembler = AppAssembler()
    @State private var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            // AppRootView is a proper SwiftUI View, so @Observable tracking works correctly.
            // The App struct does NOT participate in @Observable observation — bindings like
            // $router.path would never react to changes if used directly here.
            AppRootView(router: router, assembler: assembler)
                .onAppear {
                    wireAppDelegate()
                }
                // Handles custom-scheme deep links: listingapp://item/abc123?title=iPhone
                // SwiftUI delivers cold-start URLs via .onOpenURL AFTER .onAppear fires,
                // so the coordinator is already wired and markReady() has been called.
                .onOpenURL { url in
                    appDelegate.deepLinkHandler.coordinator?.open(url)
                }
        }
    }

    private func wireAppDelegate() {
        // Notifications
        let notifManager = assembler.container.resolve(NotificationManagerProtocol.self)
        appDelegate.notificationHandler.notificationManager = notifManager
        appDelegate.notificationHandler.appRouter = router
        Task { await notifManager.requestPermission() }

        // Deep links
        let deepLinkCoordinator = DeepLinkCoordinator(
            parser: DeepLinkParser(),
            handler: DeepLinkRouter(appRouter: router)
        )
        appDelegate.deepLinkHandler.coordinatorDidBecomeAvailable(deepLinkCoordinator)
        deepLinkCoordinator.markReady()

        // Background session + wishlist batch manager
        let batchManager = assembler.container.resolve(WishlistBatchManager.self)
        appDelegate.backgroundSessionHandler.batchManager = batchManager
        appDelegate.backgroundSessionHandler.backgroundSessionManager = assembler.backgroundSessionManager
    }
}

// MARK: - Root View

/// Owns the NavigationStack and sheet presentation.
/// Must be a SwiftUI View (not App) so that @Observable tracking fires correctly
/// when router.path or router.presentedSheet change.
private struct AppRootView: View {

    @Bindable var router: AppRouter
    let assembler: AppAssembler

    var body: some View {
        NavigationStack(path: $router.path) {
            ListingAssembly.makeView(
                router: router,
                container: assembler.container
            )
            .navigationDestination(for: AppRoute.self) { route in
                router.view(for: route)
            }
        }
        .sheet(item: $router.presentedSheet) { route in
            router.view(for: route)
        }
    }
}
