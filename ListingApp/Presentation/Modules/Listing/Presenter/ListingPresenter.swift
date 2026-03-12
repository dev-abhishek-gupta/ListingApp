//
//  ListingPresenter.swift
//  ListingApp
//

import Foundation
import Observation

/// `@Observable` VIPER Presenter for the Listing module.
///
/// **Vertical pagination (prefetch + lazy spinner)**
/// `onSectionAppeared(index:)` fires for every `SectionView` that enters the viewport.
/// - When `index >= total - prefetchThreshold (2)`: silently kick off the next page fetch.
/// - Spinner appears only if the fetch is still in-flight when the user reaches the
///   absolute last section (`distanceFromEnd == 0`).
/// - This hides network latency in the common case — data arrives before the user
///   scrolls all the way to the bottom.
///
/// **Carousel pagination (prefetch + trailing loader)**
/// `onCarouselItemAppeared(sectionId:index:)` fires for carousel items near the end.
/// Same prefetch pattern: fetch starts 3 items from the end; loader cell appears
/// only when the user reaches the trailing sentinel.
///
/// **Optimistic like/unlike**
/// `toggleLike(item:)` flips `isLiked` immediately then queues a batch event.
@Observable
@MainActor
final class ListingPresenter {

    // MARK: - Thresholds

    /// Start vertical prefetch this many sections before the end.
    private let verticalPrefetchThreshold = 2
    /// Start carousel prefetch this many items before the end.
    private let carouselPrefetchThreshold = 3

    // MARK: - Observable state

    private(set) var viewState: ListingViewState = .loading
    private(set) var isShowingCachedData: Bool = false

    // MARK: - Dependencies

    private let interactor: any ListingInteractorProtocol
    private let router: any ListingRouterProtocol
    private let batchManager: WishlistBatchManager

    // MARK: - In-flight tasks

    private var fetchTask: Task<Void, Never>?
    private var verticalPaginationTask: Task<Void, Never>?
    private var carouselPaginationTasks: [String: Task<Void, Never>] = [:]

    // MARK: - Init

    init(interactor: any ListingInteractorProtocol,
         router: any ListingRouterProtocol,
         batchManager: WishlistBatchManager) {
        self.interactor = interactor
        self.router = router
        self.batchManager = batchManager
    }

    // MARK: - View lifecycle

    func viewDidAppear() {
        switch viewState {
        case .loaded: return
        case .loading where fetchTask != nil: return
        default: loadSections()
        }
    }

    // MARK: - User intents

    func didPullToRefresh() {
        verticalPaginationTask?.cancel()
        verticalPaginationTask = nil
        carouselPaginationTasks.values.forEach { $0.cancel() }
        carouselPaginationTasks.removeAll()
        loadSections(isRefresh: true)
    }

    func didSelectItem(_ item: ItemViewModel) {
        router.navigateToDetail(id: item.id, title: item.title)
    }

    func didTapFilter() {
        router.presentFilter()
    }

    // MARK: - Collapse / expand

    func toggleSection(id: String) {
        guard case .loaded(var model) = viewState else { return }
        guard let index = model.sections.firstIndex(where: { $0.id == id }) else { return }
        model.sections[index].isExpanded.toggle()
        viewState = .loaded(model)
    }

    // MARK: - Like / wishlist (optimistic)

    func toggleLike(item: ItemViewModel) {
        guard case .loaded(var model) = viewState else { return }
        var newIsLiked = false
        var found = false
        outer: for sIdx in model.sections.indices {
            for iIdx in model.sections[sIdx].items.indices
                where model.sections[sIdx].items[iIdx].id == item.id {
                model.sections[sIdx].items[iIdx].isLiked.toggle()
                newIsLiked = model.sections[sIdx].items[iIdx].isLiked
                found = true
                break outer
            }
        }
        guard found else { return }
        viewState = .loaded(model)
        Task {
            if newIsLiked {
                await batchManager.recordLike(itemId: item.id, title: item.title)
            } else {
                await batchManager.recordUnlike(itemId: item.id)
            }
        }
    }

    // MARK: - Vertical pagination

    /// Called from `SectionView.onAppear`. Triggers prefetch or spinner as appropriate.
    func onSectionAppeared(index: Int) {
        guard case .loaded(let model) = viewState else { return }
        guard model.hasMorePages, !model.verticalPagination.isInFlight else { return }
        guard let token = model.nextPageToken else { return }

        let distanceFromEnd = model.sections.count - 1 - index
        guard distanceFromEnd <= verticalPrefetchThreshold else { return }

        // Show spinner only when the user has reached the very last section.
        loadNextVerticalPage(token: token, showSpinner: distanceFromEnd == 0)
    }

    /// Called from the explicit bottom sentinel view — guarantees the spinner is shown.
    func onReachedVerticalEnd() {
        guard case .loaded(let model) = viewState,
              model.hasMorePages,
              let token = model.nextPageToken else { return }

        // If already prefetching, upgrade to a visible spinner.
        if case .prefetching = model.verticalPagination {
            updateVerticalPaginationState(.loading)
            return
        }
        if !model.verticalPagination.isInFlight {
            loadNextVerticalPage(token: token, showSpinner: true)
        }
    }

    func retryVerticalPagination() {
        guard case .loaded(let model) = viewState,
              let token = model.nextPageToken else { return }
        loadNextVerticalPage(token: token, showSpinner: true)
    }

    // MARK: - Carousel pagination

    /// Called from `SectionView` as each carousel item enters the viewport.
    func onCarouselItemAppeared(sectionId: String, index: Int) {
        guard case .loaded(let model) = viewState,
              let sectionIdx = model.sections.firstIndex(where: { $0.id == sectionId }) else { return }
        let section = model.sections[sectionIdx]
        guard !section.carouselPagination.isInFlight,
              let token = section.carouselPagination.nextToken else { return }

        let distanceFromEnd = section.items.count - 1 - index
        guard distanceFromEnd <= carouselPrefetchThreshold else { return }

        loadCarouselPage(sectionId: sectionId, token: token, showSpinner: distanceFromEnd == 0)
    }

    /// Called from the carousel trailing sentinel — guarantees the loader cell is shown.
    func onReachedCarouselEnd(sectionId: String) {
        guard case .loaded(let model) = viewState,
              let sectionIdx = model.sections.firstIndex(where: { $0.id == sectionId }) else { return }
        let section = model.sections[sectionIdx]
        guard let token = section.carouselPagination.nextToken else { return }

        if case .prefetching = section.carouselPagination {
            updateCarouselPaginationState(sectionId: sectionId, state: .loading)
            return
        }
        if !section.carouselPagination.isInFlight {
            loadCarouselPage(sectionId: sectionId, token: token, showSpinner: true)
        }
    }

    func retryCarouselPagination(sectionId: String) {
        guard case .loaded(let model) = viewState,
              let sectionIdx = model.sections.firstIndex(where: { $0.id == sectionId }),
              let token = model.sections[sectionIdx].carouselPagination.nextToken else { return }
        loadCarouselPage(sectionId: sectionId, token: token, showSpinner: true)
    }

    // MARK: - Private: initial load

    private func loadSections(isRefresh: Bool = false) {
        fetchTask?.cancel()
        fetchTask = Task { [weak self] in
            guard let self else { return }
            viewState = .loading
            isShowingCachedData = false
            do {
                let page = isRefresh
                    ? try await interactor.refreshSections()
                    : try await interactor.fetchSections()
                guard !Task.isCancelled else { return }
                viewState = .loaded(ListingModel(
                    sections: page.sections,
                    nextPageToken: page.nextPageToken,
                    verticalPagination: page.hasMore ? .idle : .exhausted
                ))
                isShowingCachedData = page.fromCache
            } catch is CancellationError {
            } catch {
                guard !Task.isCancelled else { return }
                viewState = .error(message: error.localizedDescription)
            }
            fetchTask = nil
        }
    }

    // MARK: - Private: vertical pagination

    private func loadNextVerticalPage(token: String, showSpinner: Bool) {
        guard verticalPaginationTask == nil else { return }
        updateVerticalPaginationState(showSpinner ? .loading : .prefetching)

        verticalPaginationTask = Task { [weak self] in
            guard let self else { return }
            do {
                let page = try await interactor.fetchNextSectionPage(token: token)
                guard !Task.isCancelled else { return }
                appendSectionPage(page)
            } catch is CancellationError {
            } catch {
                guard !Task.isCancelled else { return }
                updateVerticalPaginationState(.error(message: error.localizedDescription))
            }
            verticalPaginationTask = nil
        }
    }

    private func appendSectionPage(_ page: SectionPage) {
        guard case .loaded(var model) = viewState else { return }
        model.sections.append(contentsOf: page.sections)
        model.nextPageToken = page.nextPageToken
        model.verticalPagination = page.hasMore ? .idle : .exhausted
        viewState = .loaded(model)
    }

    private func updateVerticalPaginationState(_ state: VerticalPaginationState) {
        guard case .loaded(var model) = viewState else { return }
        model.verticalPagination = state
        viewState = .loaded(model)
    }

    // MARK: - Private: carousel pagination

    private func loadCarouselPage(sectionId: String, token: String, showSpinner: Bool) {
        guard carouselPaginationTasks[sectionId] == nil else { return }
        updateCarouselPaginationState(
            sectionId: sectionId,
            state: showSpinner ? .loading : .prefetching(nextToken: token)
        )

        carouselPaginationTasks[sectionId] = Task { [weak self] in
            guard let self else { return }
            do {
                let page = try await interactor.fetchCarouselPage(sectionId: sectionId, token: token)
                guard !Task.isCancelled else { return }
                appendCarouselPage(page)
            } catch is CancellationError {
            } catch {
                guard !Task.isCancelled else { return }
                updateCarouselPaginationState(
                    sectionId: sectionId,
                    state: .error(message: error.localizedDescription)
                )
            }
            carouselPaginationTasks[sectionId] = nil
        }
    }

    private func appendCarouselPage(_ page: CarouselSectionPage) {
        guard case .loaded(var model) = viewState else { return }
        guard let idx = model.sections.firstIndex(where: { $0.id == page.sectionId }) else { return }
        model.sections[idx].items.append(contentsOf: page.items)
        model.sections[idx].carouselPagination = page.hasMore
            ? .hasMore(nextToken: page.nextPageToken!)
            : .exhausted
        viewState = .loaded(model)
    }

    private func updateCarouselPaginationState(sectionId: String, state: CarouselPaginationState) {
        guard case .loaded(var model) = viewState else { return }
        guard let idx = model.sections.firstIndex(where: { $0.id == sectionId }) else { return }
        model.sections[idx].carouselPagination = state
        viewState = .loaded(model)
    }
}
