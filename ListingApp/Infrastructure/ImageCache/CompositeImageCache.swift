//
//  CompositeImageCache.swift
//  ListingApp
//

import UIKit

/// Two-tier cache: memory-first lookup with disk fallback.
/// A disk hit is promoted to memory so subsequent lookups are instant.
final class CompositeImageCache: ImageCacheProtocol, @unchecked Sendable {

    private let memory: MemoryImageCache
    private let disk: DiskImageCache

    init(memory: MemoryImageCache = MemoryImageCache(),
         disk: DiskImageCache = DiskImageCache()) {
        self.memory = memory
        self.disk = disk
    }

    func store(_ image: UIImage, for url: URL) async {
        await memory.store(image, for: url)
        await disk.store(image, for: url)
    }

    func retrieve(for url: URL) async -> UIImage? {
        // Memory hit — fastest path
        if let cached = await memory.retrieve(for: url) {
            return cached
        }
        // Disk hit — promote to memory for subsequent requests
        if let fromDisk = await disk.retrieve(for: url) {
            await memory.store(fromDisk, for: url)
            return fromDisk
        }
        return nil
    }

    func evict(for url: URL) async {
        await memory.evict(for: url)
        await disk.evict(for: url)
    }

    func purge() async {
        await memory.purge()
        await disk.purge()
    }
}
