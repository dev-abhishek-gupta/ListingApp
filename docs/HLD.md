# High Level Design (HLD)
## ListingApp — Production iOS Application

---

## 1. Overview

ListingApp is a production-grade iOS application built with **SwiftUI**, **Clean Architecture**, and a **VIPER-adapted** presentation layer. It displays dynamic product listings with offline support, a wishlist system with batch syncing, deep linking, push notifications, image caching, and paginated data loading.

**Target Platform:** iOS 17+
**Language:** Swift 6 (strict concurrency)
**Dependencies:** Zero third-party packages

---

## 2. Architecture Overview

The application follows **Clean Architecture** layered vertically, with **VIPER** applied at the presentation layer for the Listing module.

```
┌─────────────────────────────────────────────────────────┐
│                    PRESENTATION LAYER                    │
│   SwiftUI Views  ←→  Presenters (@Observable)           │
│   Routers  ·  Interactors  ·  VIPER Assembly            │
├─────────────────────────────────────────────────────────┤
│                      DATA LAYER                          │
│   Repositories  ·  DTOs  ·  Mock Data                   │
│   Wishlist Batch Manager  ·  Sync Service               │
├─────────────────────────────────────────────────────────┤
│                     DOMAIN LAYER                         │
│   Entities  ·  Use Cases  ·  Repository Protocols       │
│   Wishlist Domain Types                                  │
├─────────────────────────────────────────────────────────┤
│                  INFRASTRUCTURE LAYER                    │
│   Network  ·  Image Cache  ·  Persistence               │
│   DI Container  ·  Logging  ·  Feature Flags            │
│   Connectivity Monitor  ·  Background Sessions          │
└─────────────────────────────────────────────────────────┘
```

### Dependency Rule
Every layer depends only on layers below it. The Domain layer has zero framework dependencies. Infrastructure provides concrete implementations behind protocol abstractions.

---

## 3. System Component Diagram

```
┌───────────────────────────────────────────────────────────────────────┐
│                          iOS Application                              │
│                                                                       │
│  ┌──────────┐    ┌──────────────────────────────────────────────┐    │
│  │AppDelegate│    │               AppAssembler (DI)              │    │
│  │ (thin)   │    │  Registers all protocols → concrete types    │    │
│  └────┬─────┘    └──────────────────┬───────────────────────────┘    │
│       │                             │                                 │
│  ┌────▼──────────────────────────────▼──────────────┐                │
│  │              App Lifecycle Coordinator             │                │
│  │  NotificationHandler · DeepLinkHandler            │                │
│  │  BackgroundSessionHandler                         │                │
│  └───────────────────────────────────────────────────┘                │
│                                                                       │
│  ┌──────────────────────────────────────────────────┐                │
│  │                    AppRouter                      │                │
│  │  NavigationStack path · Sheet presentation        │                │
│  └──────────────────┬───────────────────────────────┘                │
│                     │                                                 │
│  ┌──────────────────▼───────────────────────────────┐                │
│  │              Listing VIPER Module                  │                │
│  │                                                   │                │
│  │  ListingView ←→ ListingPresenter                  │                │
│  │       ↕               ↕                           │                │
│  │  SectionView    ListingInteractor                 │                │
│  │  ItemViews           ↕                            │                │
│  │  (Grid/             FetchListingsUseCase          │                │
│  │  Carousel/           ↕                            │                │
│  │  Stacked)      ListingRepository                  │                │
│  └───────────────────────────────────────────────────┘                │
│                                                                       │
│  ┌──────────────────────────────────────────────────┐                │
│  │                Wishlist System                    │                │
│  │  WishlistBatchManager → WishlistSyncService       │                │
│  │  PersistenceProviding (SwiftData / CoreData)      │                │
│  │  NetworkMonitor · BackgroundSessionManager        │                │
│  └───────────────────────────────────────────────────┘                │
│                                                                       │
│  ┌────────────────┐  ┌─────────────────────────────┐                │
│  │  Network Layer │  │       Image Cache            │                │
│  │  NetworkClient │  │  Memory → Disk → Composite   │                │
│  │  Interceptors  │  │  CachedAsyncImage            │                │
│  │  RetryPolicy   │  └─────────────────────────────┘                │
│  └────────────────┘                                                   │
└───────────────────────────────────────────────────────────────────────┘
```

---

## 4. Key Features

| Feature | Mechanism |
|---|---|
| **Offline Mode** | Network-first with automatic cache fallback in `ListingInteractor` |
| **Wishlist / Like** | Optimistic UI in Presenter + durable batch events in `WishlistBatchManager` |
| **Batch Sync** | Flush on count threshold, time elapsed, connectivity restore, or termination |
| **Background Upload** | `URLSession.background` via `BackgroundSessionManager` — survives app kill |
| **Vertical Pagination** | `onSectionAppeared()` triggers prefetch 2 sections before end |
| **Carousel Pagination** | `onCarouselItemAppeared()` triggers prefetch 3 items before end |
| **Deep Links** | Custom scheme (`listingapp://`) + Universal Links parsed by `DeepLinkParser` |
| **Push Notifications** | `NotificationPayload` decoded from userInfo; `NotificationRouter` maps to navigation |
| **Image Caching** | Two-tier: `MemoryImageCache` (NSCache) → `DiskImageCache` (FileManager) |
| **Persistence Switch** | `FeatureFlags.plist` key toggles between SwiftData and CoreData at launch |

---

## 5. Data Flow — Listing Screen

```
User opens app
       │
       ▼
ListingView.onAppear
       │
       ▼
ListingPresenter.viewDidAppear()
       │
       ▼
ListingInteractor.fetchSections()
       │
       ├──► Try: FetchListingsUseCase.execute()
       │           │
       │           ▼
       │    MockListingRepository (or API)
       │           │
       │    ◄── SectionPage (network data)
       │           │
       │    Save to cache (best-effort)
       │
       └──► On NetworkError: PersistenceProviding.fetchCachedSections()
                   │
            ◄── SectionPage (fromCache: true)
       │
       ▼
ListingPresenter maps SectionPage → ListingViewState.loaded(ListingModel)
       │
       ▼
SwiftUI re-renders ListingView → SectionViews
```

---

## 6. Data Flow — Wishlist Like/Unlike

```
User taps heart on item
       │
       ▼
SectionView.onLike callback
       │
       ▼
ListingPresenter.toggleLike(item:)
       │
       ├──► 1. Flip ItemViewModel.isLiked (optimistic, instant UI update)
       │
       └──► 2. WishlistBatchManager.recordLike/recordUnlike(itemId:)
                   │
                   ├──► PersistenceProviding.savePendingEvent()
                   ├──► PersistenceProviding.upsertWishlistItem() / removeWishlistItem()
                   ├──► pendingCount += 1
                   │
                   └──► flushIfNeeded()
                             │
                   ┌─────────┴──────────────┐
                   │                        │
            count >= batchSize         start/keep Timer
            + isConnected               (maxAge seconds)
                   │                        │
                   ▼                        ▼
              flush()                  flush() after timer
                   │
                   ▼
        WishlistSyncService.upload(events:)
                   │
                   ▼
        NetworkClient POST /wishlist/batch
                   │
                   ▼
        deleteEvents(ids:) — remove sent events from persistence
```

---

## 7. Pagination Flow

### Vertical Pagination

```
User scrolls down
       │
       ▼
SectionView.onAppear → onSectionAppeared(index)
       │
       ▼
ListingPresenter: distanceFromEnd = sections.count - 1 - index
       │
       ├── distanceFromEnd <= 2 (prefetch threshold): loadNextPage(showSpinner: false)
       └── distanceFromEnd == 0 (at bottom): loadNextPage(showSpinner: true)
                   │
                   ▼
        ListingInteractor.fetchNextSectionPage(token:)
                   │
                   ▼
        appendSectionPage → model.sections.append(newSections)
```

### Carousel Pagination

```
User scrolls carousel
       │
       ▼
carousel item.onAppear → onCarouselItemAppeared(sectionId, index)
       │
       ▼
ListingPresenter: distanceFromEnd = section.items.count - 1 - index
       │
       ├── <= 3 (threshold): loadCarouselPage(showSpinner: false)
       └── == 0 (last item): loadCarouselPage(showSpinner: true)
                   │
                   ▼
        ListingInteractor.fetchCarouselPage(sectionId:token:)
                   │
                   ▼
        appendCarouselPage → model.sections[idx].items.append(newItems)
```

---

## 8. Navigation Architecture

```
AppRouter (@Observable)
    │
    ├── path: NavigationPath  ── drives NavigationStack
    │
    └── presentedSheet: AppRoute?  ── drives .sheet()

AppRoute (enum):
    .listing
    .itemDetail(id: String, title: String)
    .filter

Navigation Triggers:
    Deep Link ──► DeepLinkRouter ──► AppRouter.push/present
    Notification ──► NotificationRouter ──► AppRouter.push/present
    In-App Tap ──► ListingRouter ──► AppRouter.push/present
    Back Button ──► AppRouter.pop()
```

---

## 9. Offline Strategy

```
Fetch Request
    │
    ├──► Network Available
    │        │
    │        ▼
    │    API Call Success
    │        │
    │    Save to PersistenceProviding (best-effort)
    │        │
    │    Return data (fromCache: false)
    │
    └──► Network Unavailable / NetworkError
             │
             ▼
         PersistenceProviding.fetchCachedSections()
             │
             ├── Cache exists → Return data (fromCache: true)
             │                  Show "Offline — cached data" banner
             │
             └── Cache empty → Throw ListingInteractorError.offlineAndNoCache
                               Show error view with Retry
```

---

## 10. Technology Stack

| Component | Technology |
|---|---|
| UI Framework | SwiftUI |
| State Management | Swift Observation (`@Observable`) |
| Async/Concurrency | Swift Structured Concurrency (`async/await`, `Actor`) |
| Local Persistence | SwiftData / CoreData (runtime switchable) |
| Background Transfer | URLSession Background Configuration |
| Connectivity | Network framework (`NWPathMonitor`) |
| Logging | `os.Logger` (prod) / `print` (debug) |
| Image Caching | NSCache (memory) + FileManager (disk) |
| Navigation | `NavigationStack` + `NavigationPath` |
| Deep Links | Custom URL scheme + NSUserActivity |
| Push Notifications | UNUserNotificationCenter + APNs |
| DI | Custom protocol-based container |

---

## 11. Design Principles

1. **Zero third-party dependencies** — all infrastructure built in-house for full control and no supply-chain risk
2. **Protocol-first** — every cross-boundary interaction goes through a protocol; concrete types are invisible outside their layer
3. **Constructor injection** — every class receives all dependencies at init time; no singletons except read-only configs
4. **Optimistic UI** — user feedback is instant; durability is handled asynchronously
5. **Prefetch before needed** — pagination fetches the next page before the user reaches the end
6. **Actor isolation everywhere** — every shared mutable state lives in an actor, `@Observable` class, or `@MainActor` type
7. **Single composition root** — `AppAssembler` is the only place that knows concrete types
