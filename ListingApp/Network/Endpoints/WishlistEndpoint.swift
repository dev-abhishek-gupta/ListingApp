//
//  WishlistEndpoint.swift
//  ListingApp
//

import Foundation

// MARK: - Batch upload

/// Sends a batch of pending like/unlike events to the server in a single request.
///
/// Preferred over individual per-item calls because:
/// - Fewer HTTP round-trips (better battery + bandwidth)
/// - Atomic delivery: server processes all events in one transaction
struct BatchWishlistEndpoint: EndpointProtocol {

    let events: [WishlistSyncEvent]

    var baseURL: URL { AppEnvironment.current.baseURL }
    var path: String { "/wishlist/batch" }
    var method: HTTPMethod { .post }
    var headers: [String: String] { ["Content-Type": "application/json"] }
    var queryParameters: [String: String]? { nil }
    var timeoutInterval: TimeInterval { 30 }
    var requiresAuthentication: Bool { true }

    var body: Data? {
        let payload = BatchPayload(events: events.map {
            BatchPayload.Event(
                eventId: $0.id,
                itemId: $0.itemId,
                action: $0.action.rawValue,
                timestamp: ISO8601DateFormatter().string(from: $0.timestamp)
            )
        })
        return try? JSONEncoder().encode(payload)
    }
}

// MARK: - Fetch server wishlist

/// Retrieves the full wishlist from the server.
/// Used during background sync to reconcile local ↔ server state.
struct FetchServerWishlistEndpoint: EndpointProtocol {
    var baseURL: URL { AppEnvironment.current.baseURL }
    var path: String { "/wishlist" }
    var method: HTTPMethod { .get }
    var headers: [String: String] { [:] }
    var queryParameters: [String: String]? { nil }
    var body: Data? { nil }
    var timeoutInterval: TimeInterval { 15 }
    var requiresAuthentication: Bool { true }
}

// MARK: - Response DTOs

/// Server wishlist response.
struct ServerWishlistResponse: Decodable {
    struct Item: Decodable {
        let itemId: String
        let title: String
        let addedAt: Date
    }
    let items: [Item]
}

/// Batch upload response.
struct BatchWishlistResponse: Decodable {
    let accepted: Int
    let rejected: [String]  // event IDs that the server could not process
}

// MARK: - Private payload

private struct BatchPayload: Encodable {
    struct Event: Encodable {
        let eventId: String
        let itemId: String
        let action: String
        let timestamp: String
    }
    let events: [Event]
}
