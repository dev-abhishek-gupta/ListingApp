//
//  ListingAssembly.swift
//  ListingApp
//

import SwiftUI

/// VIPER factory for the Listing module.
/// Resolves all dependencies, wires Presenter + Interactor + Router, and returns a configured View.
/// This is the only place that knows the concrete types behind every Listing protocol.
enum ListingAssembly {

    @MainActor
    static func makeView(router: AppRouter,
                         container: DependencyContainer) -> some View {
        let useCase      = container.resolve((any FetchListingsUseCaseProtocol).self)
        let cache        = container.resolve((any ImageCacheProtocol).self)
        let persistence  = container.resolve((any PersistenceProviding).self)
        let batchManager = container.resolve(WishlistBatchManager.self)

        let interactor    = ListingInteractor(fetchListingsUseCase: useCase, persistence: persistence)
        let listingRouter = ListingRouter(appRouter: router)
        let presenter     = ListingPresenter(interactor: interactor,
                                             router: listingRouter,
                                             batchManager: batchManager)

        return ListingView(presenter: presenter, cache: cache)
    }

    /// Preview-friendly factory — uses mock implementations with no DI container required.
    @MainActor
    static func makePreview() -> some View {
        let persistence  = SwiftDataStack()
        let provider     = SwiftDataPersistenceProvider(modelContainer: persistence.container)
        let networkMonitor = NetworkMonitor()
        let bgManager    = BackgroundSessionManager()
        let logger       = ConsoleLogger() as any AppLogging
        let syncService  = WishlistSyncService(
            networkClient: NetworkClient(session: .shared, interceptors: [], retryPolicy: .init()),
            backgroundSessionManager: bgManager,
            persistence: provider,
            logger: logger
        )
        let batchManager = WishlistBatchManager(
            persistence: provider,
            syncService: syncService,
            networkMonitor: networkMonitor,
            config: .default,
            logger: logger
        )
        let useCase      = FetchListingsUseCase(repository: MockListingRepository())
        let cache        = CompositeImageCache()
        let router       = AppRouter()

        let interactor    = ListingInteractor(fetchListingsUseCase: useCase, persistence: provider)
        let listingRouter = ListingRouter(appRouter: router)
        let presenter     = ListingPresenter(interactor: interactor,
                                             router: listingRouter,
                                             batchManager: batchManager)

        return ListingView(presenter: presenter, cache: cache)
    }
}
