//
//  SectionView.swift
//  ListingApp
//

import SwiftUI

/// Renders a single `SectionViewModel` — a tappable header, animated item content,
/// and an optional footer. The entire content area collapses/expands when the header
/// is tapped.
///
/// **Collapse/expand**: frame-mask accordion keeps content always in the hierarchy;
/// `frame(maxHeight:).clipped()` drives a smooth height curtain. See inline comment.
///
/// **Carousel pagination**: A trailing loader cell appears inside `LazyHStack` when
/// `section.carouselPagination` is `.loading`. An `.onAppear` on each item near the
/// end triggers `onCarouselItemAppeared` so the Presenter can prefetch early.
///
/// **Vertical pagination**: `onAppear` on each `SectionView` reports its index to
/// the Presenter via `onSectionAppeared` so the next page can be prefetched.
struct SectionView: View {

    let section: SectionViewModel
    let sectionIndex: Int
    let cache: any ImageCacheProtocol
    let registry: ItemRendererRegistry
    let onItemTap: (ItemViewModel) -> Void
    let onToggle: () -> Void
    let onLike: (ItemViewModel) -> Void
    /// Vertical pagination: report that this section appeared (for prefetch logic).
    let onSectionAppeared: (Int) -> Void
    /// Carousel pagination: report that a carousel item appeared.
    let onCarouselItemAppeared: (String, Int) -> Void
    /// Carousel trailing sentinel tapped — caller shows spinner.
    let onCarouselEnd: (String) -> Void
    let onCarouselRetry: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {

            sectionHeader

            // KEY DESIGN: content is ALWAYS in the view hierarchy.
            // `frame(maxHeight: isExpanded ? nil : 0, alignment: .top).clipped()` drives
            // a smooth height curtain without SwiftUI inventing geometry for newly inserted
            // views (which causes the "scale from corner" artifact).
            VStack(alignment: .leading, spacing: 0) {
                itemsContainer

                if !section.footer.isEmpty {
                    Text(section.footer)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal)
                        .padding(.vertical, 10)
                }
            }
            .frame(maxHeight: section.isExpanded ? nil : 0, alignment: .top)
            .clipped()

            Divider()
                .padding(.horizontal)
                .padding(.top, 4)
        }
        .animation(.easeInOut(duration: 0.3), value: section.isExpanded)
        .onAppear { onSectionAppeared(sectionIndex) }
    }

    // MARK: - Header

    private var sectionHeader: some View {
        Button(action: onToggle) {
            HStack(alignment: .center, spacing: 8) {
                Text(section.header)
                    .font(.title3.bold())
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.down")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(section.isExpanded ? 0 : -90))
            }
            .contentShape(Rectangle())
            .padding(.horizontal)
            .padding(.top, 20)
            .padding(.bottom, 10)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Container geometry (structural only)

    @ViewBuilder
    private var itemsContainer: some View {
        let renderer = registry.renderer(for: section.layout)

        switch section.layout {

        case .grid(let columns):
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns),
                spacing: 12
            ) {
                ForEach(section.items) { item in
                    itemButton(item: item, renderer: renderer)
                }
            }
            .padding(.horizontal)

        case .carousel:
            carouselContainer(renderer: renderer)

        case .stacked:
            LazyVStack(spacing: 0) {
                ForEach(Array(section.items.enumerated()), id: \.element.id) { index, item in
                    itemButton(item: item, renderer: renderer)
                        .padding(.horizontal)
                    if index < section.items.count - 1 {
                        Divider().padding(.leading, 96)
                    }
                }
            }
        }
    }

    // MARK: - Carousel container with pagination

    private func carouselContainer(renderer: AnyItemRenderer) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 12) {
                ForEach(Array(section.items.enumerated()), id: \.element.id) { index, item in
                    itemButton(item: item, renderer: renderer)
                        .onAppear {
                            onCarouselItemAppeared(section.id, index)
                        }
                }

                // Trailing loader / exhausted / error cell
                carouselPaginationTrailer
            }
            .padding(.horizontal)
        }
    }

    @ViewBuilder
    private var carouselPaginationTrailer: some View {
        switch section.carouselPagination {
        case .loading:
            CarouselLoaderCell()
                .onAppear { onCarouselEnd(section.id) }

        case .hasMore, .prefetching:
            // Invisible trigger cell — causes onCarouselEnd when it appears.
            Color.clear
                .frame(width: 1, height: 1)
                .onAppear { onCarouselEnd(section.id) }

        case .error:
            CarouselRetryCell { onCarouselRetry(section.id) }

        case .exhausted, .notApplicable:
            EmptyView()
        }
    }

    // MARK: - Tappable item wrapper

    @MainActor
    private func itemButton(item: ItemViewModel, renderer: AnyItemRenderer) -> some View {
        Button {
            onItemTap(item)
        } label: {
            renderer.render(item: item, cache: cache, onLike: { onLike(item) })
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Carousel loader cell

private struct CarouselLoaderCell: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 14)
            .fill(Color(.secondarySystemBackground))
            .frame(width: 80, height: 160)
            .overlay { ProgressView() }
    }
}

// MARK: - Carousel retry cell

private struct CarouselRetryCell: View {
    let onRetry: () -> Void
    var body: some View {
        RoundedRectangle(cornerRadius: 14)
            .fill(Color(.secondarySystemBackground))
            .frame(width: 100, height: 160)
            .overlay {
                VStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    Text("Retry")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .onTapGesture(perform: onRetry)
    }
}
