//
//  SwiftDataStack.swift
//  ListingApp
//

import Foundation
import SwiftData

/// Owns and initialises the SwiftData `ModelContainer`.
///
/// Created once at startup by `AppAssembler` and shared with `SwiftDataPersistenceProvider`.
/// Marked `@MainActor` because `ModelContainer` must be created on the main actor
/// when used with `@ModelActor` providers.
@MainActor
final class SwiftDataStack {

    let container: ModelContainer

    init() {
        let schema = Schema([
            SDCachedSection.self,
            SDWishlistRecord.self,
            SDWishlistEvent.self,
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            container = try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("SwiftDataStack: failed to create ModelContainer — \(error)")
        }
    }
}
