//
//  MemoryImageCache.swift
//  ListingApp
//

import UIKit

/// NSCache-backed in-memory image cache.
/// Using `actor` isolation for thread safety — no manual locking required.
actor MemoryImageCache: ImageCacheProtocol {

    private let cache: NSCache<NSURL, UIImage> = {
        let c = NSCache<NSURL, UIImage>()
        c.countLimit = 100
        c.totalCostLimit = 50 * 1024 * 1024 // 50 MB
        return c
    }()

    func store(_ image: UIImage, for url: URL) {
        // Approximate cost in bytes: width × height × 4 bytes (RGBA)
        let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        cache.setObject(image, forKey: url as NSURL, cost: max(cost, 1))
    }

    func retrieve(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func evict(for url: URL) {
        cache.removeObject(forKey: url as NSURL)
    }

    func purge() {
        cache.removeAllObjects()
    }
}
