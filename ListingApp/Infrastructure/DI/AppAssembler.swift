//
//  AppAssembler.swift
//  ListingApp
//

import Foundation

/// Composition root. Wires the entire object graph at app launch.
///
/// Rules:
/// - Only this file knows the concrete types behind protocols
/// - All registrations use factory closures — instantiated lazily on first resolve
/// - Order of `assembleXxx()` calls matters: later assemblers may resolve earlier ones
@MainActor
final class AppAssembler {

    let container: DependencyContainer

    /// Singletons that must be referenced after init (injected into AppDelegate lifecycle handlers).
    let networkMonitor: NetworkMonitor
    let backgroundSessionManager: BackgroundSessionManager

    init() {
        container = DependencyContainer()
        networkMonitor = NetworkMonitor()
        backgroundSessionManager = BackgroundSessionManager()
        assembleAll()
        networkMonitor.start()
    }

    // MARK: - Wiring

    private func assembleAll() {
        assembleLogging()
        assembleNetwork()
        assembleImageCache()
        assemblePersistence()
        assembleDomain()
        assembleWishlist()
        assembleNotifications()
    }

    private func assembleLogging() {
        #if DEBUG
        container.register((any AppLogging).self) { ConsoleLogger() }
        #else
        container.register((any AppLogging).self) { OSLoggerImpl() }
        #endif
    }

    private func assembleNetwork() {
        container.register((any NetworkClientProtocol).self) { [weak self] in
            guard let self else { fatalError("AppAssembler deallocated") }

            let appLogger = self.container.resolve((any AppLogging).self)
            let networkLogger = NetworkLogger(appLogger: appLogger)

            let authInterceptor = AuthInterceptor(token: AppEnvironment.current.apiKey)
            let loggingInterceptor = LoggingInterceptor(logger: networkLogger)
            let retryPolicy = RetryPolicy(
                maxAttempts: 3,
                backoffStrategy: .exponential(base: 1.0)
            )

            return NetworkClient(
                session: .shared,
                interceptors: [authInterceptor, loggingInterceptor],
                retryPolicy: retryPolicy
            )
        }
    }

    private func assembleImageCache() {
        container.register((any ImageCacheProtocol).self) {
            CompositeImageCache(
                memory: MemoryImageCache(),
                disk: DiskImageCache()
            )
        }
    }

    private func assemblePersistence() {
        // The backend is selected from FeatureFlags.plist — switch the string value
        // to change the entire storage engine without any other code change.
        let backend = FeatureFlags.current.persistenceBackend
        container.register((any PersistenceProviding).self) {
            backend.makeProvider()
        }
    }

    private func assembleDomain() {
        container.register((any ListingRepositoryProtocol).self) {
            MockListingRepository()
        }

        container.register((any FetchListingsUseCaseProtocol).self) { [weak self] in
            guard let self else { fatalError("AppAssembler deallocated") }
            let repo = self.container.resolve((any ListingRepositoryProtocol).self)
            return FetchListingsUseCase(repository: repo)
        }
    }

    private func assembleWishlist() {
        container.register(WishlistSyncService.self) { [weak self] in
            guard let self else { fatalError("AppAssembler deallocated") }
            let networkClient = self.container.resolve((any NetworkClientProtocol).self)
            let persistence   = self.container.resolve((any PersistenceProviding).self)
            let logger        = self.container.resolve((any AppLogging).self)
            return WishlistSyncService(
                networkClient: networkClient,
                backgroundSessionManager: self.backgroundSessionManager,
                persistence: persistence,
                logger: logger
            )
        }

        container.register(WishlistBatchManager.self) { [weak self] in
            guard let self else { fatalError("AppAssembler deallocated") }
            let persistence  = self.container.resolve((any PersistenceProviding).self)
            let syncService  = self.container.resolve(WishlistSyncService.self)
            let logger       = self.container.resolve((any AppLogging).self)
            return WishlistBatchManager(
                persistence: persistence,
                syncService: syncService,
                networkMonitor: self.networkMonitor,
                config: .default,
                logger: logger
            )
        }
    }

    private func assembleNotifications() {
        container.register(NotificationManagerProtocol.self) {
            NotificationManager()
        }
    }
}
