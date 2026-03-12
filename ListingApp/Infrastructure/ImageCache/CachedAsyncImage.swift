//
//  CachedAsyncImage.swift
//  ListingApp
//

import SwiftUI

/// SwiftUI View that wraps `ImageLoader` for lifecycle-correct image loading.
///
/// Uses `.task(id: url)` to automatically cancel and restart loads when the URL changes.
/// Image decoding is off the main thread (see `ImageLoader`).
///
/// Usage:
/// ```swift
/// CachedAsyncImage(url: item.imageURL, cache: appCache) { image in
///     image.resizable().aspectRatio(contentMode: .fill)
/// } placeholder: {
///     Color.gray.opacity(0.2)
/// }
/// ```
struct CachedAsyncImage<Content: View, Placeholder: View>: View {

    private let url: URL?
    private let cache: any ImageCacheProtocol
    private let content: (Image) -> Content
    private let placeholder: () -> Placeholder

    @State private var loader: ImageLoader

    init(url: URL?,
         cache: any ImageCacheProtocol,
         @ViewBuilder content: @escaping (Image) -> Content,
         @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.url = url
        self.cache = cache
        self.content = content
        self.placeholder = placeholder
        _loader = State(initialValue: ImageLoader(cache: cache))
    }

    var body: some View {
        Group {
            if let uiImage = loader.image {
                content(Image(uiImage: uiImage))
            } else if loader.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            guard let url else { return }
            loader.load(url: url)
        }
        .onDisappear {
            loader.cancel()
        }
    }
}
