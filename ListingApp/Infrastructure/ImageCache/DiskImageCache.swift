//
//  DiskImageCache.swift
//  ListingApp
//

import UIKit

/// FileManager-backed persistent image cache.
/// Using `actor` isolation — all disk I/O runs on the actor's executor (off the main thread).
actor DiskImageCache: ImageCacheProtocol {

    private let directory: URL

    init() {
        let caches = FileManager.default
            .urls(for: .cachesDirectory, in: .userDomainMask)[0]
        directory = caches.appendingPathComponent("ImageCache", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }

    func store(_ image: UIImage, for url: URL) {
        guard let data = image.jpegData(compressionQuality: 0.85) else { return }
        let file = filePath(for: url)
        try? data.write(to: file, options: .atomic)
    }

    func retrieve(for url: URL) -> UIImage? {
        let file = filePath(for: url)
        guard let data = try? Data(contentsOf: file) else { return nil }
        return UIImage(data: data)
    }

    func evict(for url: URL) {
        try? FileManager.default.removeItem(at: filePath(for: url))
    }

    func purge() {
        try? FileManager.default.removeItem(at: directory)
        try? FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }

    // MARK: - Private

    /// Hash the absolute URL string to produce a stable filename.
    private func filePath(for url: URL) -> URL {
        let hash = abs(url.absoluteString.hashValue)
        return directory.appendingPathComponent("\(hash).jpg")
    }
}
