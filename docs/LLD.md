# Low Level Design (LLD)
## ListingApp — Component-Level Specification

---

## 1. App Bootstrap & Lifecycle

### 1.1 `ListingAppApp` (App Entry Point)

```
Responsibility: Bootstrap DI, wire late-injected services, own top-level navigation

State:
  - assembler: AppAssembler   (created at launch, owns DI container)
  - router: AppRouter         (@State, reactive navigation source of truth)

Startup sequence:
  1. AppAssembler() → calls assembleAll() → registers all types in DependencyContainer
  2. NetworkMonitor.start() begins path monitoring
  3. WindowGroup renders AppRootView(router:assembler:)
  4. .onAppear fires wireAppDelegate():
       a. Resolve NotificationManagerProtocol → inject into NotificationLifecycleHandler
       b. Create DeepLinkCoordinator(parser:handler:) → inject into DeepLinkLifecycleHandler
       c. DeepLinkCoordinator.markReady() → drains buffered cold-start links
       d. Resolve WishlistBatchManager → inject into BackgroundSessionLifecycleHandler
  5. .onOpenURL handled after .onAppear (guaranteed by SwiftUI lifecycle)
```

### 1.2 `AppDelegate` + `AppLifecycleCoordinator`

```
Design: ISP (Interface Segregation Principle)
  - AppLifecycleHandling protocol defines every UIApplicationDelegate method
    with a default no-op implementation
  - Each handler implements only the methods it needs

AppLifecycleCoordinator:
  - Stores [any AppLifecycleHandling] handlers array
  - For each UIApplicationDelegate event, calls every registered handler
  - Background fetch: uses DispatchGroup + merges UIBackgroundFetchResult
  - Background URL session: forwards completionHandler to BackgroundSessionLifecycleHandler

Registered handlers:
  1. NotificationLifecycleHandler  — push registration, receive, interact
  2. DeepLinkLifecycleHandler      — continue NSUserActivity
  3. BackgroundSessionLifecycleHandler — background URL session events, termination flush
```

---

## 2. Dependency Injection

### 2.1 `DependencyContainer`

```
Storage: Dictionary<ObjectIdentifier, () -> Any>
         keyed by metatype, value is factory closure (lazy instantiation)

register<T>(_ type: T.Type, factory: @escaping () -> T)
  - Stores factory under ObjectIdentifier(type)

resolve<T>(_ type: T.Type) -> T
  - Looks up ObjectIdentifier(type)
  - Calls factory closure
  - Fatal error on missing registration (programming error, not runtime error)

Thread safety: NSLock around dictionary access (not reentrant)
```

### 2.2 Assembly order in `AppAssembler`

```
1. assembleLogging()       → AppLogging (ConsoleLogger | OSLogger)
2. assembleNetwork()       → NetworkClientProtocol
                              └── resolves AppLogging for NetworkLogger
3. assembleImageCache()    → ImageCacheProtocol (CompositeImageCache)
4. assemblePersistence()   → PersistenceProviding
                              └── backend selected from FeatureFlags.plist
5. assembleDomain()        → ListingRepositoryProtocol, FetchListingsUseCaseProtocol
6. assembleWishlist()      → WishlistSyncService, WishlistBatchManager
                              └── resolves NetworkClient, PersistenceProviding, AppLogging
7. assembleNotifications() → NotificationManagerProtocol
```

---

## 3. Network Layer

### 3.1 `NetworkClient` — Request Lifecycle

```
func _request<T: Decodable>(_ endpoint: EndpointProtocol, decoder: JSONDecoder) async throws -> T

Step 1: endpoint.asURLRequest() → URLRequest
  - Appends query parameters (Encodable → [URLQueryItem] extension)
  - Sets method, body, Content-Type: application/json, custom headers
  - Sets timeoutInterval

Step 2: Interceptor chain (before)
  for interceptor in interceptors:
      request = interceptor.intercept(request: request, endpoint: endpoint)

Step 3: Retry loop
  for attempt in 0 ..< retryPolicy.maxAttempts:
      if attempt > 0: await Task.sleep(backoff(attempt))
      if Task.isCancelled: throw CancellationError()
      do:
          (data, response) = try await urlSession.data(for: request)
          // validate: response must be HTTPURLResponse with 2xx status
          // decode: JSONDecoder.decode(T.self, from: data)
          // notify interceptors (after)
          return decoded value
      catch NetworkError (non-retryable) or CancellationError: rethrow immediately
      catch (retryable): continue loop

Step 4: If all attempts fail → throw NetworkError.maxRetriesExceeded

Completion surface:
  @discardableResult
  func request<T>(_:decoder:completion:) -> Cancellable {
      let task = Task { result = await _request; completion(.success(result)) }
      return AnyCancellable { task.cancel() }
  }

Combine surface:
  func requestPublisher<T>(_:decoder:) -> AnyPublisher<T, NetworkError> {
      Future { promise in Task { ... _request ... promise(.success/failure) } }
          .eraseToAnyPublisher()
  }
```

### 3.2 `EndpointProtocol` — Default Implementation

```
Default values (extension):
  - headers: [:]
  - queryParameters: nil
  - body: nil
  - timeoutInterval: 30.0
  - requiresAuthentication: false

asURLRequest() algorithm:
  1. var components = URLComponents(url: baseURL.appendingPathComponent(path))
  2. if queryParameters: components.queryItems = queryParameters.map { URLQueryItem(name:value:) }
  3. var request = URLRequest(url: components.url!, timeoutInterval: timeoutInterval)
  4. request.httpMethod = method.rawValue
  5. request.httpBody = body
  6. for (key, value) in headers: request.setValue(value, forHTTPHeaderField: key)
  7. if body != nil: request.setValue("application/json", forHTTPHeaderField: "Content-Type")
```

### 3.3 `RetryPolicy` — Backoff Calculation

```
BackoffStrategy:
  .constant(interval)       → always wait `interval`
  .linear(interval)         → wait `interval * attempt`
  .exponential(base)        → wait `base^attempt` (capped internally)

Presets:
  .noRetry       = RetryPolicy(maxAttempts: 1, backoffStrategy: .constant(0))
  .default       = RetryPolicy(maxAttempts: 3, backoffStrategy: .exponential(base: 1.0))
  custom         = RetryPolicy(maxAttempts: N, backoffStrategy: .linear(2.0))
```

---

## 4. Image Cache

### 4.1 Cache Key Strategy

```
MemoryImageCache:  URL.absoluteString as NSString key for NSCache
DiskImageCache:    SHA256-like URL hash as filename (avoids path traversal)
                   Stored in: FileManager.cachesDirectory / "ImageCache" / <hash>
                   Extension: .jpg (JPEG compression at 0.85 quality)
```

### 4.2 `CompositeImageCache` — Read Path

```
retrieve(for url: URL) async -> UIImage?
  1. memory.retrieve(for: url)          → hit? return immediately
  2. disk.retrieve(for: url)            → hit?
       a. memory.store(image, for: url)  (promote to memory)
       b. return image
  3. return nil                         → miss: caller fetches from network
```

### 4.3 `ImageLoader` — Task Lifecycle

```
@Observable @MainActor final class ImageLoader

load(url: URL) async:
  cancel()   // cancel any in-flight task first
  isLoading = true
  loadTask = Task.detached(priority: .utility) {
      if let cached = await cache.retrieve(for: url): return cached
      let (data, _) = try await URLSession.shared.data(from: url)
      let image = UIImage(data: data)
      await cache.store(image, for: url)
      return image
  }
  image = try await loadTask.value   // back on MainActor via .value
  isLoading = false

cancel():
  loadTask?.cancel()
  loadTask = nil
  isLoading = false
```

---

## 5. Persistence Layer

### 5.1 `PersistenceProviding` — Protocol Surface

```
// Listing Cache
func saveSections(_ sections: [ListingSection]) async throws
func fetchCachedSections() async throws -> [ListingSection]?
func clearSectionCache() async throws

// Wishlist
func fetchWishlistItemIds() async throws -> Set<String>
func fetchAllWishlistItems() async throws -> [WishlistItem]
func upsertWishlistItem(_ item: WishlistItem) async throws
func removeWishlistItem(itemId: String) async throws

// Sync Events
func savePendingEvent(_ event: WishlistSyncEvent) async throws
func fetchPendingEvents() async throws -> [WishlistSyncEvent]
func deleteEvents(ids: [String]) async throws
```

### 5.2 `SwiftDataPersistenceProvider` — `@ModelActor` actor

```
@ModelActor actor SwiftDataPersistenceProvider: PersistenceProviding

Thread safety: @ModelActor macro creates custom actor executor bound to ModelContext
  - All model access serialized on dedicated executor
  - No manual locking needed

Models:
  SDCachedSection   → @Attribute(.unique) id, header, footer, layoutHint,
                      isInitiallyExpanded, itemsJSON: Data, cachedAt: Date
  SDWishlistRecord  → @Attribute(.unique) itemId, title, addedAt
  SDWishlistEvent   → @Attribute(.unique) eventId, itemId, action, timestamp, isSent

Encoding items: section.items.map { CodableListingItem(from: $0) } → JSON → Data
Decoding items: JSONDecoder → [CodableListingItem] → map { $0.toListingItem }
```

### 5.3 `CoreDataPersistenceProvider` — actor

```
actor CoreDataPersistenceProvider: PersistenceProviding

Thread safety: actor guarantees serial access; context pinned to actor
Context: NSManagedObjectContext on private queue (newBackgroundContext())

Entities (programmatic model, no .xcdatamodeld):
  CDCachedSection   → id (String), header, footer, layoutHint,
                      isInitiallyExpanded (Bool), itemsJSON (Data), cachedAt (Date)
  CDWishlistRecord  → itemId (String), title (String), addedAt (Date)
  CDWishlistEvent   → eventId (String), itemId, action, timestamp, isSent (Bool)

Bulk delete: NSBatchDeleteRequest for clearSectionCache and deleteEvents
Fetch: NSFetchRequest<NSManagedObject> with NSPredicate and NSSortDescriptor
```

### 5.4 `PersistenceBackend` — Runtime Switching

```
enum PersistenceBackend: String {
    case swiftData = "swiftData"
    case coreData  = "coreData"
}

func makeProvider() -> any PersistenceProviding {
    switch self {
    case .swiftData:
        let stack = SwiftDataStack()
        return SwiftDataPersistenceProvider(modelContainer: stack.container)
    case .coreData:
        let stack = CoreDataStack()
        return CoreDataPersistenceProvider(stack: stack)
    }
}

Selection: FeatureFlags.current.persistenceBackend reads "persistenceBackend" from plist
```

---

## 6. VIPER Listing Module

### 6.1 `ListingPresenter` — State Machine

```
viewState: ListingViewState
  .loading           → spinner shown
  .loaded(model)     → sections displayed
  .error(message)    → error view with Retry

ListingModel {
    sections: [SectionViewModel]          (mutable — appended, items toggled)
    nextPageToken: String?                (nil = last page)
    verticalPagination: VerticalPaginationState
}

viewState transitions:
  viewDidAppear() → .loading → (fetch) → .loaded / .error
  didPullToRefresh() → .loading → (refresh) → .loaded / .error
  onSectionAppeared(index) → triggers prefetch / spinner (in-place mutation)
  appendSectionPage(page) → in-place mutation of loaded model
  toggleSection(id) → in-place mutation of loaded model
  toggleLike(item) → in-place mutation (optimistic)
```

### 6.2 `ListingPresenter` — Pagination Guards

```
Vertical:
  guard model.hasMorePages            // nextPageToken != nil
  guard !model.verticalPagination.isInFlight  // no active task
  guard let token = model.nextPageToken
  guard distanceFromEnd <= 2          // prefetch threshold

  loadNextVerticalPage(token:showSpinner:)
    guard verticalPaginationTask == nil  // double-guard against race
    verticalPaginationTask = Task { ... }
    verticalPaginationTask = nil on completion

Carousel:
  guard !section.carouselPagination.isInFlight
  guard let token = section.carouselPagination.nextToken
  guard distanceFromEnd <= 3          // carousel threshold

  loadCarouselPage(sectionId:token:showSpinner:)
    guard carouselPaginationTasks[sectionId] == nil
    carouselPaginationTasks[sectionId] = Task { ... }
    carouselPaginationTasks[sectionId] = nil on completion

Upgrade from prefetch to visible spinner:
  if case .prefetching = pagination: updateState(.loading); return
  // don't start a second task
```

### 6.3 `ListingInteractor` — Offline Strategy

```
fetchSections() async throws -> SectionPage:
  1. likedIds = await persistence.fetchWishlistItemIds() ?? []
  2. try:
       page = await fetchListingsUseCase.execute()
       await persistence.saveSections(page.sections)  // best-effort (try?)
       return makeSectionPage(from: page, likedIds: likedIds, fromCache: false)
  3. catch NetworkError:
       if let cached = await persistence.fetchCachedSections(), !cached.isEmpty:
           return makeSectionPage(from: fakeFirstPage(cached), ..., fromCache: true)
       throw ListingInteractorError.offlineAndNoCache

makeSectionPage(from page: ListingPage, likedIds: Set<String>, fromCache: Bool) -> SectionPage:
  SectionPage(
      sections: page.sections.map { SectionViewModel.from($0, likedIds: likedIds) },
      nextPageToken: page.nextPageToken,
      fromCache: fromCache
  )
```

### 6.4 `SectionView` — Layout Switch + Registry

```
itemsContainer (@ViewBuilder):
  renderer = registry.renderer(for: section.layout)

  switch section.layout {
  case .grid(let columns):
      LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: columns))
      ForEach(section.items) { itemButton(item:renderer:) }

  case .carousel:
      carouselContainer(renderer:)

  case .stacked:
      LazyVStack(spacing: 0)
      ForEach(enumerated) { index, item in
          itemButton(item:renderer:).padding(.horizontal)
          if index < count - 1 { Divider() }
      }
  }

carouselContainer:
  ScrollView(.horizontal)
  LazyHStack
  ForEach(enumerated) { index, item in
      itemButton(item:renderer:)
          .onAppear { onCarouselItemAppeared(section.id, index) }
  }
  carouselPaginationTrailer   // trailing sentinel or loader

carouselPaginationTrailer:
  .loading    → CarouselLoaderCell + .onAppear { onCarouselEnd(section.id) }
  .hasMore    → invisible Color.clear(1×1) + .onAppear { onCarouselEnd(section.id) }
  .prefetching → invisible sentinel (same as .hasMore)
  .error      → CarouselRetryCell { onCarouselRetry(section.id) }
  .exhausted  → EmptyView()
  .notApplicable → EmptyView()
```

### 6.5 `ItemRendererRegistry` — Type Erasure

```
struct ItemRendererRegistry {
    private var renderers: [LayoutType: AnyItemRenderer]

    mutating func register(_ renderer: AnyItemRenderer, for layout: LayoutType)
    func renderer(for layout: LayoutType) -> AnyItemRenderer

    static func makeDefault() -> ItemRendererRegistry {
        var r = ItemRendererRegistry()
        r.register(AnyItemRenderer(GridItemRenderer()), for: .grid(columns: 2))
        r.register(AnyItemRenderer(CarouselItemRenderer()), for: .carousel)
        r.register(AnyItemRenderer(StackedItemRenderer()), for: .stacked)
        return r
    }
}

AnyItemRenderer:
    private let _render: (ItemViewModel, any ImageCacheProtocol, () -> Void) -> AnyView
    func render(item:cache:onLike:) -> AnyView { _render(item, cache, onLike) }
```

---

## 7. Wishlist Batch System

### 7.1 `WishlistBatchManager` — Flush Triggers

```
Trigger 1: Count
  recordLike/Unlike → pendingCount += 1
  flushIfNeeded():
    if pendingCount >= config.batchSize && isConnected: flush()

Trigger 2: Timer (age threshold)
  flushIfNeeded():
    if pendingCount < config.batchSize: scheduleFlushTimerIfNeeded()
  scheduleFlushTimerIfNeeded():
    if flushTimer == nil:
        flushTimer = Timer.scheduledTimer(withTimeInterval: config.maxAge) { flush() }

Trigger 3: Connectivity restore
  startConnectivityObserver():
    Task { for await isConnected in networkMonitor.connectivityStream {
        if isConnected && pendingCount > 0: flush()
    }}

Trigger 4: App termination
  flushOnTermination():
    syncService.uploadPendingEventsInBackground()  // background URLSession
    cancelFlushTimer()

Trigger 5: App background
  flushOnBackground():
    if isConnected: Task { flush() }  // use remaining bg execution time
```

### 7.2 `WishlistSyncService` — Upload Paths

```
Foreground upload (normal):
  func upload(events: [WishlistSyncEvent]) async throws
    endpoint = BatchWishlistEndpoint(events: events)
    POST /wishlist/batch with JSON body
    On success: BatchManager deletes sent events

Background upload (termination):
  func uploadPendingEventsInBackground()
    events = await persistence.fetchPendingEvents()
    url = BatchWishlistEndpoint(events: events).asURLRequest().url
    BackgroundSessionManager.uploadEventsInBackground(events, to: url)
    // OS delivers request even after app kill

Server sync (reconciliation):
  func syncWithServer() async throws
    GET /wishlist → ServerWishlistResponse
    pendingLikes, pendingUnlikes = categorize(pendingEvents)
    for serverItem in response.items:
        if serverItem.itemId in pendingUnlikes: skip  // local intent wins
        if serverItem.itemId not in localIds: upsertWishlistItem()
```

### 7.3 `BackgroundSessionManager` — Upload Flow

```
URLSession.background(withIdentifier: "com.listingapp.wishlist.background")
  sessionSendsLaunchEvents = true
  isDiscretionary = false (user-initiated data)

uploadEventsInBackground(events: [WishlistSyncEvent], to url: URL):
  1. encode events to JSON → tempFile in .cachesDirectory
  2. session.uploadTask(with: request, fromFile: tempFile).resume()

urlSession(_:task:didCompleteWithError:):
  1. delete tempFile
  2. if completionHandler set: completionHandler() on MainActor

AppDelegate receives:
  application(_:handleEventsForBackgroundURLSession:completionHandler:):
    BackgroundSessionLifecycleHandler stores completionHandler
    completionHandler called from urlSessionDidFinishEvents(forBackgroundURLSession:)
```

---

## 8. Deep Link System

### 8.1 `DeepLinkParser` — URL Parsing

```
Supported schemes:
  Custom: listingapp://
  Universal: https://listingapp.com/

Route registry:
  "item"    → requires queryItem("id"), optional("title"), optional("category")
              → DeepLink.itemDetail(id:title:category:)
  "filter"  → optional("category"), optional("sort")
              → DeepLink.filter(category:sort:)
  "search"  → requires queryItem("q")
              → DeepLink.search(query:)
  ""        → DeepLink.listing
  unknown   → DeepLink.unknown(rawPath:)

Validation:
  DeepLinkURLContext.require(queryKey) throws DeepLinkError.missingParameter
```

### 8.2 `DeepLinkCoordinator` — Cold Start Buffering

```
State:
  isReady: Bool = false
  pendingLink: DeepLink? = nil
  pendingActivity: NSUserActivity? = nil

open(url: URL):
  if !isReady: pendingLink = parser.parse(url); return
  handler.handle(parser.parse(url))

markReady():
  isReady = true
  if let link = pendingLink: handler.handle(link); pendingLink = nil
  if let activity = pendingActivity: handle activity; pendingActivity = nil
```

---

## 9. Push Notification System

### 9.1 `NotificationPayload` — Decoding

```
struct NotificationPayload: Sendable {
    enum NotificationType: String { case normal, silent }
    enum TargetScreen: String { case listing, itemDetail, filter }

    let type: NotificationType
    let targetScreen: TargetScreen
    let data: [String: String]

    init?(userInfo: [AnyHashable: Any]) {
        guard let type = userInfo["type"] as? String,
              let screen = userInfo["screen"] as? String else { return nil }
        // failable init returns nil for malformed payloads
    }
}
```

### 9.2 Notification Routing

```
Normal push (foreground):
  UNUserNotificationCenter willPresent → NotificationLifecycleHandler
      → NotificationManager.handleForeground(payload)
      → Posts Notification.Name.notificationReceived (for in-app banner)
      → NotificationRouter.route(payload) → AppRouter.push/present

Silent push (background):
  application didReceiveRemoteNotification → NotificationLifecycleHandler
      → NotificationManager.handleBackground(payload)
      → completionHandler(.newData)

APNs registration:
  NotificationManager.requestPermission() async:
      UNUserNotificationCenter.requestAuthorization(options: [.alert, .badge, .sound])
      await MainActor: UIApplication.shared.registerForRemoteNotifications()
```

---

## 10. Feature Flags

### 10.1 `FeatureFlags` — Plist-Driven

```
FeatureFlags.plist keys (type → key name):
  Bool    → isCarouselEnabled
  Bool    → isGridEnabled
  Bool    → isNetworkLoggingEnabled
  String  → persistenceBackend ("swiftData" | "coreData")

static var current: FeatureFlags { FeatureFlags(plist: "FeatureFlags") }

init(plist name: String):
  guard let url = Bundle.main.url(forResource: name, withExtension: "plist"),
        let dict = NSDictionary(contentsOf: url) as? [String: Any] else {
      // safe defaults: all features enabled, swiftData backend
  }

persistenceBackend: PersistenceBackend:
  PersistenceBackend(rawValue: dict["persistenceBackend"] as? String ?? "") ?? .swiftData
```

---

## 11. Concurrency Model

| Type | Isolation | Reason |
|---|---|---|
| `ListingPresenter` | `@Observable @MainActor` | Drives UI — must be on main thread |
| `AppRouter` | `@Observable @MainActor` | Navigation state — must be on main thread |
| `WishlistBatchManager` | `@Observable @MainActor` | Observable sync state for UI |
| `NetworkMonitor` | `@Observable @MainActor` | `isConnected` read by UI + presenter |
| `SwiftDataPersistenceProvider` | `@ModelActor actor` | Custom executor bound to ModelContext |
| `CoreDataPersistenceProvider` | `actor` | Serial access to NSManagedObjectContext |
| `MemoryImageCache` | `actor` | Thread-safe NSCache mutations |
| `DiskImageCache` | `actor` | Thread-safe FileManager operations |
| `NetworkClient` | `@unchecked Sendable` | URLSession is internally thread-safe |
| `WishlistSyncService` | `Sendable` (no mutable state) | Pure stateless service |
| `ImageLoader` | `@Observable @MainActor` | `image` property drives UI |
| `DeepLinkCoordinator` | `@MainActor` | Drives AppRouter navigation |
| `NotificationRouter` | `@MainActor` | Drives AppRouter navigation |

---

## 12. Error Handling Strategy

```
Layer         Error Type                 Handling
──────────────────────────────────────────────────────────────
Network       NetworkError (enum)        Retried by RetryPolicy; propagated to caller
Interactor    ListingInteractorError     Offline+NoCache → shown to user with Retry
Presenter     viewState .error(message) Shows error view with Retry button
Repository    ListingRepositoryError     Propagated as NetworkError to caller
DeepLink      DeepLinkError             Logged; navigation falls back gracefully
Notification  nil payload (failable init) Silently ignored; no crash
Persistence   Generic Error             Best-effort cache save (try?); fetch errors propagated
```
