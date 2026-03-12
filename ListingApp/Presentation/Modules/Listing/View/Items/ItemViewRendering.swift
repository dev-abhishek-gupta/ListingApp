//
//  ItemViewRendering.swift
//  ListingApp
//

import SwiftUI

// MARK: - Protocol

/// Any type that can render a single `ItemViewModel` into a View.
///
/// `onLike` is passed through so each renderer can position the heart button
/// appropriately for its layout (grid: top-right corner; stacked: trailing edge).
protocol ItemViewRendering {
    associatedtype Body: View
    @MainActor func render(item: ItemViewModel,
                           cache: any ImageCacheProtocol,
                           onLike: @escaping () -> Void) -> Body
}

// MARK: - Type-erased wrapper

struct AnyItemRenderer {
    private let _render: @MainActor (ItemViewModel, any ImageCacheProtocol, @escaping () -> Void) -> AnyView

    init<R: ItemViewRendering>(_ renderer: R) {
        self._render = { item, cache, onLike in
            AnyView(renderer.render(item: item, cache: cache, onLike: onLike))
        }
    }

    @MainActor
    func render(item: ItemViewModel,
                cache: any ImageCacheProtocol,
                onLike: @escaping () -> Void) -> AnyView {
        _render(item, cache, onLike)
    }
}

// MARK: - Registry

/// Maps `LayoutType` → `AnyItemRenderer`.
/// To add a new layout: register a renderer and update `LayoutType`. Zero changes to `SectionView`.
struct ItemRendererRegistry {

    private var renderers: [LayoutType: AnyItemRenderer] = [:]

    mutating func register(_ renderer: AnyItemRenderer, for layout: LayoutType) {
        renderers[layout] = renderer
    }

    func renderer(for layout: LayoutType) -> AnyItemRenderer {
        if let exact = renderers[layout] { return exact }
        if case .grid = layout, let fallback = renderers[.grid(columns: 2)] { return fallback }
        return renderers[.stacked] ?? AnyItemRenderer(StackedItemRenderer())
    }

    static func makeDefault() -> ItemRendererRegistry {
        var registry = ItemRendererRegistry()
        registry.register(AnyItemRenderer(GridItemRenderer()),     for: .grid(columns: 2))
        registry.register(AnyItemRenderer(CarouselItemRenderer()), for: .carousel)
        registry.register(AnyItemRenderer(StackedItemRenderer()),  for: .stacked)
        return registry
    }
}
