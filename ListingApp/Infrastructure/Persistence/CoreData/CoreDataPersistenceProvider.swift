//
//  CoreDataPersistenceProvider.swift
//  ListingApp
//

import Foundation
import CoreData

/// `PersistenceProviding` implementation backed by CoreData.
///
/// All operations run on a dedicated `NSManagedObjectContext` background context,
/// returned from `CoreDataStack.newBackgroundContext()`.
///
/// **Thread safety**
/// The `actor` guarantees serial access. The background context is pinned to the
/// actor — every `perform` block executes on the context's private queue, giving us
/// CoreData's recommended threading model at zero extra cost.
actor CoreDataPersistenceProvider: PersistenceProviding {

    private let context: NSManagedObjectContext

    init(stack: CoreDataStack) {
        self.context = stack.newBackgroundContext()
    }

    // MARK: - Listing cache

    func saveSections(_ sections: [ListingSection]) throws {
        // Wipe existing cache
        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: "CDCachedSection")
        let existing = try context.fetch(fetchRequest)
        existing.forEach { context.delete($0) }

        let encoder = JSONEncoder()
        for section in sections {
            let codableItems = section.items.map { CodableListingItem(from: $0) }
            let itemsJSON = try encoder.encode(codableItems)
            let obj = NSEntityDescription.insertNewObject(
                forEntityName: "CDCachedSection",
                into: context
            )
            obj.setValue(section.id, forKey: "id")
            obj.setValue(section.header, forKey: "header")
            obj.setValue(section.footer, forKey: "footer")
            obj.setValue(section.layoutHint, forKey: "layoutHint")
            obj.setValue(section.isInitiallyExpanded, forKey: "isInitiallyExpanded")
            obj.setValue(itemsJSON, forKey: "itemsJSON")
            obj.setValue(Date(), forKey: "cachedAt")
        }
        try context.save()
    }

    func fetchCachedSections() throws -> [ListingSection]? {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CDCachedSection")
        request.sortDescriptors = [NSSortDescriptor(key: "cachedAt", ascending: true)]
        let records = try context.fetch(request)
        guard !records.isEmpty else { return nil }
        let decoder = JSONDecoder()
        return try records.map { obj in
            guard
                let id        = obj.value(forKey: "id") as? String,
                let header    = obj.value(forKey: "header") as? String,
                let footer    = obj.value(forKey: "footer") as? String,
                let layout    = obj.value(forKey: "layoutHint") as? String,
                let expanded  = obj.value(forKey: "isInitiallyExpanded") as? Bool,
                let itemsJSON = obj.value(forKey: "itemsJSON") as? Data
            else {
                throw CoreDataPersistenceError.missingRequiredField
            }
            let codableItems = try decoder.decode([CodableListingItem].self, from: itemsJSON)
            return ListingSection(
                id: id,
                header: header,
                items: codableItems.map { $0.toListingItem },
                footer: footer,
                layoutHint: layout,
                isInitiallyExpanded: expanded
            )
        }
    }

    func clearSectionCache() throws {
        let request = NSFetchRequest<NSFetchRequestResult>(entityName: "CDCachedSection")
        let deleteRequest = NSBatchDeleteRequest(fetchRequest: request)
        try context.execute(deleteRequest)
        try context.save()
    }

    // MARK: - Wishlist

    func fetchWishlistItemIds() throws -> Set<String> {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CDWishlistRecord")
        let records = try context.fetch(request)
        let ids = records.compactMap { $0.value(forKey: "itemId") as? String }
        return Set(ids)
    }

    func fetchAllWishlistItems() throws -> [WishlistItem] {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CDWishlistRecord")
        request.sortDescriptors = [NSSortDescriptor(key: "addedAt", ascending: false)]
        return try context.fetch(request).compactMap { obj in
            guard
                let itemId  = obj.value(forKey: "itemId") as? String,
                let title   = obj.value(forKey: "title") as? String,
                let addedAt = obj.value(forKey: "addedAt") as? Date
            else { return nil }
            return WishlistItem(itemId: itemId, title: title, addedAt: addedAt)
        }
    }

    func upsertWishlistItem(_ item: WishlistItem) throws {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CDWishlistRecord")
        request.predicate = NSPredicate(format: "itemId == %@", item.itemId)
        request.fetchLimit = 1
        let existing = try context.fetch(request).first

        let obj = existing ?? NSEntityDescription.insertNewObject(
            forEntityName: "CDWishlistRecord", into: context
        )
        obj.setValue(item.itemId, forKey: "itemId")
        obj.setValue(item.title, forKey: "title")
        obj.setValue(item.addedAt, forKey: "addedAt")
        try context.save()
    }

    func removeWishlistItem(itemId: String) throws {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CDWishlistRecord")
        request.predicate = NSPredicate(format: "itemId == %@", itemId)
        request.fetchLimit = 1
        if let obj = try context.fetch(request).first {
            context.delete(obj)
            try context.save()
        }
    }

    // MARK: - Wishlist events

    func savePendingEvent(_ event: WishlistSyncEvent) throws {
        let obj = NSEntityDescription.insertNewObject(
            forEntityName: "CDWishlistEvent", into: context
        )
        obj.setValue(event.id, forKey: "eventId")
        obj.setValue(event.itemId, forKey: "itemId")
        obj.setValue(event.action.rawValue, forKey: "action")
        obj.setValue(event.timestamp, forKey: "timestamp")
        obj.setValue(false, forKey: "isSent")
        try context.save()
    }

    func fetchPendingEvents() throws -> [WishlistSyncEvent] {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CDWishlistEvent")
        request.predicate = NSPredicate(format: "isSent == NO")
        request.sortDescriptors = [NSSortDescriptor(key: "timestamp", ascending: true)]
        return try context.fetch(request).compactMap { obj in
            guard
                let eventId   = obj.value(forKey: "eventId") as? String,
                let itemId    = obj.value(forKey: "itemId") as? String,
                let actionRaw = obj.value(forKey: "action") as? String,
                let timestamp = obj.value(forKey: "timestamp") as? Date,
                let action    = WishlistAction(rawValue: actionRaw)
            else { return nil }
            return WishlistSyncEvent(id: eventId, itemId: itemId, action: action, timestamp: timestamp)
        }
    }

    func deleteEvents(ids: [String]) throws {
        let request = NSFetchRequest<NSFetchRequestResult>(entityName: "CDWishlistEvent")
        request.predicate = NSPredicate(format: "eventId IN %@", ids)
        let deleteRequest = NSBatchDeleteRequest(fetchRequest: request)
        try context.execute(deleteRequest)
        try context.save()
    }
}

// MARK: - Errors

enum CoreDataPersistenceError: Error {
    case missingRequiredField
}
