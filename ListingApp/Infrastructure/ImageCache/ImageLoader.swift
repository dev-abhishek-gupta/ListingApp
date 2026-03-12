//
//  ImageLoader.swift
//  ListingApp
//

import UIKit
import Observation

/// `@Observable` image loader with Task-based cancellation and integrated cache support.
///
/// Usage:
///   ```swift
///   let loader = ImageLoader(cache: compositeCache)
///   loader.load(url: someURL)
///   // To cancel:
///   loader.cancel()
///   ```
@Observable
@MainActor
final class ImageLoader {

    // MARK: - Observable state

    private(set) var image: UIImage?
    private(set) var isLoading: Bool = false
    private(set) var error: Error?

    // MARK: - Dependencies

    private let cache: any ImageCacheProtocol
    private var loadTask: Task<Void, Never>?

    // MARK: - Init

    init(cache: any ImageCacheProtocol) {
        self.cache = cache
    }

    // MARK: - Public API

    func load(url: URL) {
        // Cancel any pending load before starting a new one
        loadTask?.cancel()
        loadTask = Task {
            await performLoad(url: url)
        }
    }

    func cancel() {
        loadTask?.cancel()
        loadTask = nil
    }

    // MARK: - Private

    private func performLoad(url: URL) async {
        // Fast path: return cached image immediately
        if let cached = await cache.retrieve(for: url) {
            self.image = cached
            return
        }

        isLoading = true
        error = nil

        do {
            let (data, _) = try await URLSession.shared.data(from: url)

            guard !Task.isCancelled else { return }

            // Decode image on a background thread to avoid main-thread blocking
            let decoded = await Task.detached(priority: .utility) {
                UIImage(data: data)
            }.value

            guard !Task.isCancelled, let uiImage = decoded else { return }

            await cache.store(uiImage, for: url)
            self.image = uiImage
        } catch {
            guard !Task.isCancelled else { return }
            self.error = error
        }

        isLoading = false
    }
}
