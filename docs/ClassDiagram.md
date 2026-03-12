# Class Diagrams
## ListingApp — Mermaid Diagrams

> Render with any Mermaid-compatible viewer (GitHub, VS Code + Mermaid extension, mermaid.live)

---

## 1. Overall System Relationships

```mermaid
graph TD
    App[ListingAppApp] --> Assembler[AppAssembler]
    App --> Router[AppRouter]
    App --> Delegate[AppDelegate]

    Delegate --> Coordinator[AppLifecycleCoordinator]
    Coordinator --> NLH[NotificationLifecycleHandler]
    Coordinator --> DLLH[DeepLinkLifecycleHandler]
    Coordinator --> BSLH[BackgroundSessionLifecycleHandler]

    Assembler --> Container[DependencyContainer]
    Assembler --> NetworkMonitor
    Assembler --> BackgroundSessionManager

    Router --> AppRoute

    subgraph VIPER[Listing VIPER Module]
        LV[ListingView] --> LP[ListingPresenter]
        LP --> LI[ListingInteractor]
        LP --> LR[ListingRouter]
        LP --> WBM[WishlistBatchManager]
        LI --> UseCase[FetchListingsUseCase]
        LR --> Router
    end

    subgraph Domain
        UseCase --> Repo[ListingRepositoryProtocol]
        Repo --> Mock[MockListingRepository]
    end

    subgraph Wishlist
        WBM --> SyncService[WishlistSyncService]
        WBM --> Persistence[PersistenceProviding]
        WBM --> NetworkMonitor
        SyncService --> NetworkClient
        SyncService --> BackgroundSessionManager
    end

    subgraph Network
        NetworkClient --> Interceptors
        NetworkClient --> RetryPolicy
        Interceptors --> NetworkLogger
    end

    subgraph Cache[Image Cache]
        CompositeImageCache --> MemoryImageCache
        CompositeImageCache --> DiskImageCache
    end
```

---

## 2. Domain Layer

```mermaid
classDiagram
    class ListingItem {
        +String id
        +String title
        +String subtitle
        +URL? imageURL
        +String? badge
        +String sectionID
    }

    class ListingSection {
        +String id
        +String header
        +[ListingItem] items
        +String footer
        +String layoutHint
        +Bool isInitiallyExpanded
        +String? carouselNextPageToken
        +init(id:header:items:footer:layoutHint:isInitiallyExpanded:carouselNextPageToken:)
    }

    class ListingPage {
        +[ListingSection] sections
        +String? nextPageToken
        +Bool hasMore
    }

    class CarouselPage {
        +String sectionId
        +[ListingItem] items
        +String? nextPageToken
        +Bool hasMore
    }

    class ListingRepositoryProtocol {
        <<protocol>>
        +fetchSections() ListingPage
        +fetchSectionsNextPage(token:) ListingPage
        +fetchCarouselNextPage(sectionId:token:) CarouselPage
        +fetchItem(id:) ListingItem
    }

    class FetchListingsUseCaseProtocol {
        <<protocol>>
        +execute() ListingPage
        +executeNextPage(token:) ListingPage
        +executeCarouselPage(sectionId:token:) CarouselPage
    }

    class FetchListingsUseCase {
        -repository: ListingRepositoryProtocol
        +execute() ListingPage
        +executeNextPage(token:) ListingPage
        +executeCarouselPage(sectionId:token:) CarouselPage
    }

    class WishlistItem {
        +String itemId
        +String title
        +Date addedAt
        +String id
    }

    class WishlistSyncEvent {
        +String id
        +String itemId
        +WishlistAction action
        +Date timestamp
    }

    class WishlistAction {
        <<enum>>
        like
        unlike
    }

    ListingPage "1" *-- "many" ListingSection
    ListingSection "1" *-- "many" ListingItem
    CarouselPage "1" *-- "many" ListingItem
    FetchListingsUseCase ..|> FetchListingsUseCaseProtocol
    FetchListingsUseCase --> ListingRepositoryProtocol
    WishlistSyncEvent --> WishlistAction
```

---

## 3. Network Layer

```mermaid
classDiagram
    class NetworkClientProtocol {
        <<protocol>>
        +request(endpoint:decoder:) T
        +request(endpoint:decoder:completion:) Cancellable
        +requestPublisher(endpoint:decoder:) AnyPublisher
    }

    class NetworkClient {
        -session: URLSession
        -interceptors: [InterceptorProtocol]
        -retryPolicy: RetryPolicy
        +request(endpoint:decoder:) T
        +request(endpoint:decoder:completion:) Cancellable
        +requestPublisher(endpoint:decoder:) AnyPublisher
        -_request(endpoint:decoder:) T
    }

    class EndpointProtocol {
        <<protocol>>
        +baseURL: URL
        +path: String
        +method: HTTPMethod
        +headers: [String:String]
        +queryParameters: [String:String]?
        +body: Data?
        +timeoutInterval: TimeInterval
        +requiresAuthentication: Bool
        +asURLRequest() URLRequest
    }

    class HTTPMethod {
        <<enum>>
        get
        post
        put
        patch
        delete
    }

    class NetworkError {
        <<enum>>
        invalidURL
        invalidResponse
        statusCode(Int, Data?)
        noData
        decodingFailure(Error)
        cancelled
        timeout
        noInternetConnection
        maxRetriesExceeded
        underlying(Error)
    }

    class InterceptorProtocol {
        <<protocol>>
        +intercept(request:endpoint:) URLRequest
        +didReceive(response:data:for:error:)
    }

    class AuthInterceptor {
        -token: String
        +intercept(request:endpoint:) URLRequest
    }

    class LoggingInterceptor {
        -logger: NetworkLogger
        +intercept(request:endpoint:) URLRequest
        +didReceive(response:data:for:error:)
    }

    class NetworkLogger {
        -appLogger: AppLogging
        -queue: DispatchQueue
        +logRequest(URLRequest)
        +logResponse(HTTPURLResponse, Data?, URLRequest)
        +logError(Error, URLRequest)
    }

    class RetryPolicy {
        +maxAttempts: Int
        +backoffStrategy: BackoffStrategy
        +noRetry$ RetryPolicy
        +default$ RetryPolicy
    }

    class BackoffStrategy {
        <<enum>>
        constant(TimeInterval)
        linear(TimeInterval)
        exponential(base: TimeInterval)
    }

    class CURLFormatter {
        <<static>>
        +format(URLRequest) String
    }

    NetworkClient ..|> NetworkClientProtocol
    NetworkClient --> InterceptorProtocol
    NetworkClient --> RetryPolicy
    AuthInterceptor ..|> InterceptorProtocol
    LoggingInterceptor ..|> InterceptorProtocol
    LoggingInterceptor --> NetworkLogger
    NetworkLogger --> CURLFormatter
    RetryPolicy --> BackoffStrategy
```

---

## 4. Persistence Layer

```mermaid
classDiagram
    class PersistenceProviding {
        <<protocol>>
        +saveSections([ListingSection])
        +fetchCachedSections() [ListingSection]?
        +clearSectionCache()
        +fetchWishlistItemIds() Set~String~
        +fetchAllWishlistItems() [WishlistItem]
        +upsertWishlistItem(WishlistItem)
        +removeWishlistItem(itemId:)
        +savePendingEvent(WishlistSyncEvent)
        +fetchPendingEvents() [WishlistSyncEvent]
        +deleteEvents(ids:)
    }

    class PersistenceBackend {
        <<enum>>
        swiftData
        coreData
        +makeProvider() PersistenceProviding
    }

    class SwiftDataPersistenceProvider {
        <<@ModelActor actor>>
        -modelContext: ModelContext
        +saveSections([ListingSection])
        +fetchCachedSections() [ListingSection]?
        +savePendingEvent(WishlistSyncEvent)
        +fetchPendingEvents() [WishlistSyncEvent]
    }

    class CoreDataPersistenceProvider {
        <<actor>>
        -context: NSManagedObjectContext
        +saveSections([ListingSection])
        +fetchCachedSections() [ListingSection]?
        +savePendingEvent(WishlistSyncEvent)
        +fetchPendingEvents() [WishlistSyncEvent]
    }

    class SwiftDataStack {
        +container: ModelContainer
    }

    class CoreDataStack {
        -persistentContainer: NSPersistentContainer
        +newBackgroundContext() NSManagedObjectContext
    }

    class SDCachedSection {
        <<@Model>>
        +id: String
        +header: String
        +footer: String
        +layoutHint: String
        +isInitiallyExpanded: Bool
        +itemsJSON: Data
        +cachedAt: Date
    }

    class SDWishlistRecord {
        <<@Model>>
        +itemId: String
        +title: String
        +addedAt: Date
    }

    class SDWishlistEvent {
        <<@Model>>
        +eventId: String
        +itemId: String
        +action: String
        +timestamp: Date
        +isSent: Bool
    }

    class CodableListingItem {
        +id: String
        +title: String
        +imageURLString: String?
        +init(from: ListingItem)
        +toListingItem: ListingItem
    }

    SwiftDataPersistenceProvider ..|> PersistenceProviding
    CoreDataPersistenceProvider ..|> PersistenceProviding
    SwiftDataPersistenceProvider --> SwiftDataStack
    CoreDataPersistenceProvider --> CoreDataStack
    SwiftDataPersistenceProvider --> SDCachedSection
    SwiftDataPersistenceProvider --> SDWishlistRecord
    SwiftDataPersistenceProvider --> SDWishlistEvent
    SwiftDataPersistenceProvider --> CodableListingItem
    CoreDataPersistenceProvider --> CodableListingItem
    PersistenceBackend --> PersistenceProviding
```

---

## 5. VIPER Listing Module

```mermaid
classDiagram
    class ListingView {
        <<SwiftUI View>>
        -presenter: ListingPresenter
        -cache: ImageCacheProtocol
        -registry: ItemRendererRegistry
        +body: some View
        -listingContent(model:) View
        -verticalPaginationFooter(model:) View
    }

    class ListingPresenter {
        <<@Observable @MainActor>>
        +viewState: ListingViewState
        +isShowingCachedData: Bool
        -interactor: ListingInteractorProtocol
        -router: ListingRouterProtocol
        -batchManager: WishlistBatchManager
        -verticalPaginationTask: Task?
        -carouselPaginationTasks: [String:Task]
        +viewDidAppear()
        +didPullToRefresh()
        +didSelectItem(ItemViewModel)
        +toggleSection(id:)
        +toggleLike(item:)
        +onSectionAppeared(index:)
        +onReachedVerticalEnd()
        +onCarouselItemAppeared(sectionId:index:)
        +onReachedCarouselEnd(sectionId:)
        +retryVerticalPagination()
        +retryCarouselPagination(sectionId:)
    }

    class ListingInteractorProtocol {
        <<protocol>>
        +fetchSections() SectionPage
        +refreshSections() SectionPage
        +fetchNextSectionPage(token:) SectionPage
        +fetchCarouselPage(sectionId:token:) CarouselSectionPage
        +fetchWishlistItemIds() Set~String~
    }

    class ListingInteractor {
        -fetchListingsUseCase: FetchListingsUseCaseProtocol
        -persistence: PersistenceProviding
        +fetchSections() SectionPage
        +refreshSections() SectionPage
        +fetchNextSectionPage(token:) SectionPage
        +fetchCarouselPage(sectionId:token:) CarouselSectionPage
        -makeSectionPage(from:likedIds:fromCache:) SectionPage
    }

    class ListingRouterProtocol {
        <<protocol>>
        +navigateToDetail(id:title:)
        +presentFilter()
        +pop()
    }

    class ListingRouter {
        -appRouter: AppRouter
        +navigateToDetail(id:title:)
        +presentFilter()
        +pop()
    }

    class ListingViewState {
        <<enum>>
        loading
        loaded(ListingModel)
        error(message: String)
    }

    class ListingModel {
        +sections: [SectionViewModel]
        +nextPageToken: String?
        +verticalPagination: VerticalPaginationState
        +hasMorePages: Bool
    }

    class SectionViewModel {
        +id: String
        +header: String
        +items: [ItemViewModel]
        +footer: String
        +layout: LayoutType
        +isExpanded: Bool
        +carouselPagination: CarouselPaginationState
        +from(ListingSection, likedIds:)$ SectionViewModel
    }

    class ItemViewModel {
        +id: String
        +title: String
        +subtitle: String
        +imageURL: URL?
        +badge: String?
        +isLiked: Bool
        +from(ListingItem, likedIds:)$ ItemViewModel
    }

    class LayoutType {
        <<enum>>
        grid(columns: Int)
        carousel
        stacked
        +from(hint:)$ LayoutType
    }

    class VerticalPaginationState {
        <<enum>>
        idle
        prefetching
        loading
        exhausted
        error(message:)
        +isInFlight: Bool
    }

    class CarouselPaginationState {
        <<enum>>
        notApplicable
        hasMore(nextToken:)
        prefetching(nextToken:)
        loading
        exhausted
        error(message:)
        +isInFlight: Bool
        +nextToken: String?
    }

    class SectionView {
        <<SwiftUI View>>
        +section: SectionViewModel
        +sectionIndex: Int
        +onItemTap: (ItemViewModel)->Void
        +onToggle: ()->Void
        +onLike: (ItemViewModel)->Void
        +onSectionAppeared: (Int)->Void
        +onCarouselItemAppeared: (String,Int)->Void
        +onCarouselEnd: (String)->Void
        +onCarouselRetry: (String)->Void
    }

    class ItemRendererRegistry {
        -renderers: [LayoutType:AnyItemRenderer]
        +register(AnyItemRenderer, for:)
        +renderer(for:) AnyItemRenderer
        +makeDefault()$ ItemRendererRegistry
    }

    class AnyItemRenderer {
        -_render: closure
        +render(item:cache:onLike:) AnyView
    }

    ListingView --> ListingPresenter
    ListingView --> ItemRendererRegistry
    ListingView --> SectionView
    ListingPresenter --> ListingInteractorProtocol
    ListingPresenter --> ListingRouterProtocol
    ListingPresenter --> ListingViewState
    ListingInteractor ..|> ListingInteractorProtocol
    ListingRouter ..|> ListingRouterProtocol
    ListingViewState --> ListingModel
    ListingModel "1" *-- "many" SectionViewModel
    SectionViewModel "1" *-- "many" ItemViewModel
    SectionViewModel --> LayoutType
    SectionViewModel --> CarouselPaginationState
    ListingModel --> VerticalPaginationState
    SectionView --> SectionViewModel
    ItemRendererRegistry --> AnyItemRenderer
    ItemRendererRegistry --> LayoutType
```

---

## 6. Wishlist System

```mermaid
classDiagram
    class WishlistBatchManager {
        <<@Observable @MainActor>>
        +pendingCount: Int
        +isSyncing: Bool
        +lastSyncDate: Date?
        +lastSyncError: Error?
        -persistence: PersistenceProviding
        -syncService: WishlistSyncService
        -networkMonitor: NetworkMonitor
        -config: WishlistFlushConfig
        -flushTimer: Timer?
        +recordLike(itemId:title:)
        +recordUnlike(itemId:)
        +flushOnTermination()
        +flushOnBackground()
        -flushIfNeeded()
        -flush()
        -scheduleFlushTimerIfNeeded()
        -startConnectivityObserver()
    }

    class WishlistSyncService {
        <<Sendable>>
        -networkClient: NetworkClientProtocol
        -backgroundSessionManager: BackgroundSessionManager
        -persistence: PersistenceProviding
        +upload(events:)
        +uploadPendingEventsInBackground()
        +syncWithServer()
    }

    class WishlistFlushConfig {
        <<Sendable struct>>
        +batchSize: Int
        +maxAge: TimeInterval
        +default$ WishlistFlushConfig
        +aggressive$ WishlistFlushConfig
        +conservative$ WishlistFlushConfig
    }

    class NetworkMonitor {
        <<@Observable @MainActor>>
        +isConnected: Bool
        +connectivityStream: AsyncStream~Bool~
        +start()
        +stop()
    }

    class BackgroundSessionManager {
        <<NSObject URLSessionDelegate>>
        -session: URLSession
        -completionHandler: (()->Void)?
        +setBackgroundCompletionHandler(()->Void)
        +uploadEventsInBackground([WishlistSyncEvent], to: URL)
        +urlSessionDidFinishEvents(URLSession)
    }

    WishlistBatchManager --> WishlistSyncService
    WishlistBatchManager --> WishlistFlushConfig
    WishlistBatchManager --> NetworkMonitor
    WishlistSyncService --> BackgroundSessionManager
```

---

## 7. Navigation & Routing

```mermaid
classDiagram
    class AppRouter {
        <<@Observable @MainActor>>
        +path: NavigationPath
        +presentedSheet: AppRoute?
        +push(AppRoute)
        +pop()
        +popToRoot()
        +present(AppRoute)
        +dismissSheet()
        +view(for: AppRoute) some View
    }

    class AppRoute {
        <<enum Hashable Identifiable>>
        listing
        itemDetail(id:String, title:String)
        filter
    }

    class DeepLinkCoordinator {
        <<@MainActor>>
        -parser: DeepLinkParsing
        -handler: DeepLinkHandling
        -isReady: Bool
        -pendingLink: DeepLink?
        +open(URL)
        +continueActivity(NSUserActivity)
        +markReady()
    }

    class DeepLinkParser {
        -routeHandlers: [String: handler]
        +parse(URL) DeepLink
    }

    class DeepLink {
        <<enum>>
        listing
        itemDetail(id:title:category:)
        filter(category:sort:)
        search(query:)
        unknown(rawPath:)
    }

    class DeepLinkRouter {
        <<@MainActor DeepLinkHandling>>
        -appRouter: AppRouter
        +handle(DeepLink)
    }

    class NotificationRouter {
        <<@MainActor>>
        -appRouter: AppRouter
        +route(NotificationPayload)
    }

    class ListingRouter {
        -appRouter: AppRouter
        +navigateToDetail(id:title:)
        +presentFilter()
        +pop()
    }

    AppRouter --> AppRoute
    DeepLinkCoordinator --> DeepLinkParser
    DeepLinkCoordinator --> DeepLinkRouter
    DeepLinkParser --> DeepLink
    DeepLinkRouter --> AppRouter
    NotificationRouter --> AppRouter
    ListingRouter --> AppRouter
```

---

## 8. Infrastructure & DI

```mermaid
classDiagram
    class AppAssembler {
        <<@MainActor>>
        +container: DependencyContainer
        +networkMonitor: NetworkMonitor
        +backgroundSessionManager: BackgroundSessionManager
        -assembleAll()
        -assembleLogging()
        -assembleNetwork()
        -assembleImageCache()
        -assemblePersistence()
        -assembleDomain()
        -assembleWishlist()
        -assembleNotifications()
    }

    class DependencyContainer {
        -factories: [ObjectIdentifier: ()->Any]
        -lock: NSLock
        +register(Type, factory:)
        +resolve(Type) T
    }

    class AppLogging {
        <<protocol Sendable>>
        +log(message:level:file:function:line:)
        +debug(message:)
        +info(message:)
        +warning(message:)
        +error(message:)
    }

    class ConsoleLogger {
        +log(message:level:file:function:line:)
    }

    class OSLoggerImpl {
        -osLog: Logger
        +log(message:level:file:function:line:)
    }

    class ImageCacheProtocol {
        <<protocol Sendable>>
        +store(UIImage, for: URL)
        +retrieve(for: URL) UIImage?
        +evict(for: URL)
        +purge()
    }

    class MemoryImageCache {
        <<actor>>
        -cache: NSCache
        +store(UIImage, for: URL)
        +retrieve(for: URL) UIImage?
    }

    class DiskImageCache {
        <<actor>>
        -cacheDirectory: URL
        +store(UIImage, for: URL)
        +retrieve(for: URL) UIImage?
    }

    class CompositeImageCache {
        -memory: MemoryImageCache
        -disk: DiskImageCache
        +store(UIImage, for: URL)
        +retrieve(for: URL) UIImage?
    }

    class FeatureFlags {
        +isCarouselEnabled: Bool
        +isGridEnabled: Bool
        +isNetworkLoggingEnabled: Bool
        +persistenceBackend: PersistenceBackend
        +current$ FeatureFlags
    }

    class AppEnvironment {
        <<enum>>
        debug
        staging
        production
        +current$ AppEnvironment
        +baseURL: URL
        +apiKey: String
    }

    AppAssembler --> DependencyContainer
    ConsoleLogger ..|> AppLogging
    OSLoggerImpl ..|> AppLogging
    CompositeImageCache ..|> ImageCacheProtocol
    MemoryImageCache ..|> ImageCacheProtocol
    DiskImageCache ..|> ImageCacheProtocol
    CompositeImageCache --> MemoryImageCache
    CompositeImageCache --> DiskImageCache
```

---

## 9. App Lifecycle

```mermaid
classDiagram
    class AppLifecycleHandling {
        <<protocol>>
        +applicationDidFinishLaunching()
        +applicationWillTerminate()
        +applicationDidEnterBackground()
        +applicationWillEnterForeground()
        +didRegisterForRemoteNotifications(deviceToken:)
        +didReceiveRemoteNotification(userInfo:completionHandler:)
        +willPresentNotification(notification:completionHandler:)
        +didReceiveNotificationResponse(response:completionHandler:)
        +continueUserActivity(userActivity:)
        +handleEventsForBackgroundURLSession(identifier:completionHandler:)
    }

    class AppLifecycleCoordinator {
        -handlers: [AppLifecycleHandling]
        +register(AppLifecycleHandling)
        +applicationWillTerminate()
        +didReceiveRemoteNotification(completionHandler:)
        +handleEventsForBackgroundURLSession(completionHandler:)
    }

    class NotificationLifecycleHandler {
        +notificationManager: NotificationManagerProtocol?
        +appRouter: AppRouter?
        +didRegisterForRemoteNotifications(deviceToken:)
        +didReceiveRemoteNotification(userInfo:completionHandler:)
        +willPresentNotification(completionHandler:)
        +didReceiveNotificationResponse(completionHandler:)
    }

    class DeepLinkLifecycleHandler {
        +coordinator: DeepLinkCoordinator?
        +continueUserActivity(userActivity:)
    }

    class BackgroundSessionLifecycleHandler {
        +batchManager: WishlistBatchManager?
        +backgroundSessionManager: BackgroundSessionManager?
        -backgroundCompletionHandler: (()->Void)?
        +handleEventsForBackgroundURLSession(completionHandler:)
        +applicationWillTerminate()
        +applicationDidEnterBackground()
    }

    AppLifecycleCoordinator --> AppLifecycleHandling
    NotificationLifecycleHandler ..|> AppLifecycleHandling
    DeepLinkLifecycleHandler ..|> AppLifecycleHandling
    BackgroundSessionLifecycleHandler ..|> AppLifecycleHandling
```

---

## 10. Item Rendering System

```mermaid
classDiagram
    class ItemViewRendering {
        <<protocol>>
        +render(item: ItemViewModel, cache: ImageCacheProtocol, onLike: ()->Void) some View
    }

    class AnyItemRenderer {
        -_render: (ItemViewModel, ImageCacheProtocol, ()->Void) -> AnyView
        +render(item:cache:onLike:) AnyView
        +init(ItemViewRendering)
    }

    class ItemRendererRegistry {
        -renderers: [LayoutType: AnyItemRenderer]
        +register(AnyItemRenderer, for: LayoutType)
        +renderer(for: LayoutType) AnyItemRenderer
        +makeDefault()$ ItemRendererRegistry
    }

    class GridItemView {
        <<SwiftUI View>>
        +item: ItemViewModel
        +cache: ImageCacheProtocol
        +onLike: ()->Void
        -CachedAsyncImage
        -LikeButton
    }

    class CarouselItemView {
        <<SwiftUI View>>
        +item: ItemViewModel
        +cache: ImageCacheProtocol
        +onLike: ()->Void
        -gradient overlay
        -LikeButton (top-trailing)
    }

    class StackedItemView {
        <<SwiftUI View>>
        +item: ItemViewModel
        +cache: ImageCacheProtocol
        +onLike: ()->Void
        -thumbnail image
        -LikeButton (trailing)
    }

    class LikeButton {
        <<SwiftUI View>>
        +isLiked: Bool
        +onTap: ()->Void
        -heart.fill icon
        -spring animation
    }

    class GridItemRenderer {
        +render(item:cache:onLike:) GridItemView
    }

    class CarouselItemRenderer {
        +render(item:cache:onLike:) CarouselItemView
    }

    class StackedItemRenderer {
        +render(item:cache:onLike:) StackedItemView
    }

    GridItemRenderer ..|> ItemViewRendering
    CarouselItemRenderer ..|> ItemViewRendering
    StackedItemRenderer ..|> ItemViewRendering
    AnyItemRenderer --> ItemViewRendering
    ItemRendererRegistry --> AnyItemRenderer
    GridItemRenderer --> GridItemView
    CarouselItemRenderer --> CarouselItemView
    StackedItemRenderer --> StackedItemView
    GridItemView --> LikeButton
    CarouselItemView --> LikeButton
    StackedItemView --> LikeButton
```
