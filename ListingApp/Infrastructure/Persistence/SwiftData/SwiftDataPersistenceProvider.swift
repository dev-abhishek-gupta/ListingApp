//
//  SwiftDataPersistenceProvider.swift
//  ListingApp
//

import Foundation
import SwiftData

/// `PersistenceProviding` implementation backed by SwiftData.
///
/// Uses `@ModelActor` so all model access is automatically serialised on a
/// dedicated actor executor — no manual locking or `DispatchQueue` needed.
///
/// **Thread safety**
/// `@ModelActor` creates a custom executor bound to the `ModelContext`. All
/// `async` calls to this actor are serialized through that executor, making
/// concurrent access impossible.
@ModelActor
actor SwiftDataPersistenceProvider: PersistenceProviding {

    // `modelContext` and `modelContainer` are injected by `@ModelActor`.

    // MARK: - Listing cache

    func saveSections(_ sections: [ListingSection]) throws {
        try modelContext.delete(model: SDCachedSection.self)
        let encoder = JSONEncoder()
        for section in sections {
            let codableItems = section.items.map { CodableListingItem(from: $0) }
            let itemsJSON = try encoder.encode(codableItems)
            modelContext.insert(SDCachedSection(
                id: section.id,
                header: section.header,
                footer: section.footer,
                layoutHint: section.layoutHint,
                isInitiallyExpanded: section.isInitiallyExpanded,
                itemsJSON: itemsJSON
            ))
        }
        try modelContext.save()
    }

    func fetchCachedSections() throws -> [ListingSection]? {
        let descriptor = FetchDescriptor<SDCachedSection>(
            sortBy: [SortDescriptor(\.cachedAt)]
        )
        let records = try modelContext.fetch(descriptor)
        guard !records.isEmpty else { return nil }
        let decoder = JSONDecoder()
        return try records.map { record in
            let codableItems = try decoder.decode([CodableListingItem].self, from: record.itemsJSON)
            return ListingSection(
                id: record.id,
                header: record.header,
                items: codableItems.map { $0.toListingItem },
                footer: record.footer,
                layoutHint: record.layoutHint,
                isInitiallyExpanded: record.isInitiallyExpanded
            )
        }
    }

    func clearSectionCache() throws {
        try modelContext.delete(model: SDCachedSection.self)
        try modelContext.save()
    }

    // MARK: - Wishlist

    func fetchWishlistItemIds() throws -> Set<String> {
        let records = try modelContext.fetch(FetchDescriptor<SDWishlistRecord>())
        return Set(records.map(\.itemId))
    }

    func fetchAllWishlistItems() throws -> [WishlistItem] {
        let descriptor = FetchDescriptor<SDWishlistRecord>(
            sortBy: [SortDescriptor(\.addedAt, order: .reverse)]
        )
        return try modelContext.fetch(descriptor).map {
            WishlistItem(itemId: $0.itemId, title: $0.title, addedAt: $0.addedAt)
        }
    }

    func upsertWishlistItem(_ item: WishlistItem) throws {
        var descriptor = FetchDescriptor<SDWishlistRecord>(
            predicate: #Predicate { $0.itemId == item.itemId }
        )
        descriptor.fetchLimit = 1
        if let existing = try modelContext.fetch(descriptor).first {
            existing.title = item.title
            existing.addedAt = item.addedAt
        } else {
            modelContext.insert(SDWishlistRecord(
                itemId: item.itemId,
                title: item.title,
                addedAt: item.addedAt
            ))
        }
        try modelContext.save()
    }

    func removeWishlistItem(itemId: String) throws {
        var descriptor = FetchDescriptor<SDWishlistRecord>(
            predicate: #Predicate { $0.itemId == itemId }
        )
        descriptor.fetchLimit = 1
        if let record = try modelContext.fetch(descriptor).first {
            modelContext.delete(record)
            try modelContext.save()
        }
    }

    // MARK: - Wishlist events

    func savePendingEvent(_ event: WishlistSyncEvent) throws {
        modelContext.insert(SDWishlistEvent(
            eventId: event.id,
            itemId: event.itemId,
            action: event.action.rawValue,
            timestamp: event.timestamp
        ))
        try modelContext.save()
    }

    func fetchPendingEvents() throws -> [WishlistSyncEvent] {
        let isSent = false
        let descriptor = FetchDescriptor<SDWishlistEvent>(
            predicate: #Predicate { $0.isSent == isSent },
            sortBy: [SortDescriptor(\.timestamp)]
        )
        return try modelContext.fetch(descriptor).compactMap { record in
            guard let action = WishlistAction(rawValue: record.action) else { return nil }
            return WishlistSyncEvent(
                id: record.eventId,
                itemId: record.itemId,
                action: action,
                timestamp: record.timestamp
            )
        }
    }

    func deleteEvents(ids: [String]) throws {
        let descriptor = FetchDescriptor<SDWishlistEvent>(
            predicate: #Predicate { ids.contains($0.eventId) }
        )
        let records = try modelContext.fetch(descriptor)
        records.forEach { modelContext.delete($0) }
        try modelContext.save()
    }
}
