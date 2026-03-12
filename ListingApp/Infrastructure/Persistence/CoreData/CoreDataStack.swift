//
//  CoreDataStack.swift
//  ListingApp
//

import Foundation
import CoreData

/// Owns the `NSPersistentContainer` and creates the `NSManagedObjectModel` programmatically.
///
/// **Why programmatic model?**
/// Avoids shipping an `.xcdatamodeld` bundle file while keeping the model definition
/// fully version-controlled alongside the Swift code.
///
/// **Migration strategy**
/// For lightweight migration, pass `NSMigratePersistentStoresAutomaticallyOption: true`
/// and `NSInferMappingModelAutomaticallyOption: true` in the store description options.
final class CoreDataStack: @unchecked Sendable {

    static let storeName = "ListingAppCoreData"

    // MARK: - Container

    let container: NSPersistentContainer

    init() {
        container = NSPersistentContainer(
            name: Self.storeName,
            managedObjectModel: Self.makeModel()
        )
        let description = container.persistentStoreDescriptions.first
        description?.setOption(true as NSNumber,
                               forKey: NSMigratePersistentStoresAutomaticallyOption)
        description?.setOption(true as NSNumber,
                               forKey: NSInferMappingModelAutomaticallyOption)

        container.loadPersistentStores { _, error in
            if let error {
                // In production, consider graceful degradation instead of crash.
                fatalError("CoreDataStack: persistent store failed to load — \(error)")
            }
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }

    // MARK: - Background context factory

    func newBackgroundContext() -> NSManagedObjectContext {
        let ctx = container.newBackgroundContext()
        ctx.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        ctx.automaticallyMergesChangesFromParent = true
        return ctx
    }

    // MARK: - Model definition

    private static func makeModel() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()
        model.entities = [
            makeCachedSectionEntity(),
            makeWishlistRecordEntity(),
            makeWishlistEventEntity(),
        ]
        return model
    }

    private static func makeCachedSectionEntity() -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = "CDCachedSection"
        entity.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        entity.properties = [
            attribute("id",                 .stringAttributeType,  optional: false),
            attribute("header",             .stringAttributeType),
            attribute("footer",             .stringAttributeType),
            attribute("layoutHint",         .stringAttributeType),
            attribute("isInitiallyExpanded",.booleanAttributeType),
            attribute("itemsJSON",          .binaryDataAttributeType),
            attribute("cachedAt",           .dateAttributeType),
        ]
        return entity
    }

    private static func makeWishlistRecordEntity() -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = "CDWishlistRecord"
        entity.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        entity.properties = [
            attribute("itemId",  .stringAttributeType, optional: false),
            attribute("title",   .stringAttributeType),
            attribute("addedAt", .dateAttributeType),
        ]
        return entity
    }

    private static func makeWishlistEventEntity() -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = "CDWishlistEvent"
        entity.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        entity.properties = [
            attribute("eventId",   .stringAttributeType, optional: false),
            attribute("itemId",    .stringAttributeType),
            attribute("action",    .stringAttributeType),
            attribute("timestamp", .dateAttributeType),
            attribute("isSent",    .booleanAttributeType),
        ]
        return entity
    }

    private static func attribute(
        _ name: String,
        _ type: NSAttributeType,
        optional: Bool = true
    ) -> NSAttributeDescription {
        let attr = NSAttributeDescription()
        attr.name = name
        attr.attributeType = type
        attr.isOptional = optional
        return attr
    }
}
