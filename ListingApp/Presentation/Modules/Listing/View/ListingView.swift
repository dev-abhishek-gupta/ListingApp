//
//  ListingView.swift
//  ListingApp
//

import SwiftUI

/// The SwiftUI View for the Listing VIPER module.
/// This is a thin rendering shell — all state and intent live in `ListingPresenter`.
struct ListingView: View {

    @State var presenter: ListingPresenter
    private let cache: any ImageCacheProtocol
    private let registry = ItemRendererRegistry.makeDefault()

    init(presenter: ListingPresenter, cache: any ImageCacheProtocol) {
        _presenter = State(initialValue: presenter)
        self.cache = cache
    }

    var body: some View {
        Group {
            switch presenter.viewState {
            case .loading:
                loadingView
            case .error(let message):
                errorView(message: message)
            case .loaded(let model):
                listingContent(model: model)
            }
        }
        .navigationTitle("Listings")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    presenter.didTapFilter()
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                }
                .disabled(presenter.viewState == .loading)
            }
        }
        .refreshable {
            presenter.didPullToRefresh()
        }
        .onAppear {
            presenter.viewDidAppear()
        }
    }

    // MARK: - Loading state

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Loading listings…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Error state

    private func errorView(message: String) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.orange)

            Text("Something went wrong")
                .font(.headline)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button("Try Again") {
                presenter.didPullToRefresh()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Loaded state

    private func listingContent(model: ListingModel) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                // Offline banner — non-blocking, sits above the content
                if presenter.isShowingCachedData {
                    offlineBanner
                }

                ForEach(Array(model.sections.enumerated()), id: \.element.id) { index, section in
                    SectionView(
                        section: section,
                        sectionIndex: index,
                        cache: cache,
                        registry: registry,
                        onItemTap: { item in
                            presenter.didSelectItem(item)
                        },
                        onToggle: {
                            presenter.toggleSection(id: section.id)
                        },
                        onLike: { item in
                            presenter.toggleLike(item: item)
                        },
                        onSectionAppeared: { idx in
                            presenter.onSectionAppeared(index: idx)
                        },
                        onCarouselItemAppeared: { sectionId, itemIndex in
                            presenter.onCarouselItemAppeared(sectionId: sectionId, index: itemIndex)
                        },
                        onCarouselEnd: { sectionId in
                            presenter.onReachedCarouselEnd(sectionId: sectionId)
                        },
                        onCarouselRetry: { sectionId in
                            presenter.retryCarouselPagination(sectionId: sectionId)
                        }
                    )
                }

                // Vertical pagination footer
                verticalPaginationFooter(model: model)
            }
        }
    }

    // MARK: - Vertical pagination footer

    @ViewBuilder
    private func verticalPaginationFooter(model: ListingModel) -> some View {
        switch model.verticalPagination {
        case .loading:
            HStack(spacing: 12) {
                ProgressView()
                Text("Loading more…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .onAppear { presenter.onReachedVerticalEnd() }

        case .error(let message):
            VStack(spacing: 8) {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Retry") {
                    presenter.retryVerticalPagination()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding()

        case .idle, .prefetching:
            // Invisible sentinel — triggers onReachedVerticalEnd when it scrolls into view
            Color.clear
                .frame(height: 1)
                .onAppear { presenter.onReachedVerticalEnd() }

        case .exhausted:
            EmptyView()
        }
    }

    // MARK: - Offline banner

    private var offlineBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.slash")
                .font(.caption.bold())
            Text("Offline — showing cached data")
                .font(.caption.bold())
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Color.orange.opacity(0.9), in: Capsule())
        .padding(.vertical, 8)
    }
}
