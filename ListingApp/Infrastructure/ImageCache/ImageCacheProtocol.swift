//
//  ImageCacheProtocol.swift
//  ListingApp
//

import UIKit

/// Abstraction over any image storage backend.
/// All methods are `async` to support both synchronous in-memory and async disk operations
/// behind the same interface without forcing callers to care about implementation details.
protocol ImageCacheProtocol: Sendable {
    func store(_ image: UIImage, for url: URL) async
    func retrieve(for url: URL) async -> UIImage?
    func evict(for url: URL) async
    func purge() async
}
