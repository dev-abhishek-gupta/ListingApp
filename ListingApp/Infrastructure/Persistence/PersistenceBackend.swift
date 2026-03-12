//
//  PersistenceBackend.swift
//  ListingApp
//

import Foundation

/// Selects which local persistence engine backs `PersistenceProviding`.
///
/// Switch between backends via `FeatureFlags.plist`:
/// ```xml
/// <key>persistenceBackend</key>
/// <string>swiftData</string>   <!-- or "coreData" -->
/// ```
///
/// **Choosing a backend**
/// | Backend   | Min OS   | Pros                                | Cons                             |
/// |-----------|----------|-------------------------------------|----------------------------------|
/// | SwiftData | iOS 17   | Declarative `@Model`, Swift-native  | Newer, less battle-tested         |
/// | CoreData  | iOS 3    | Mature, well-documented, migration  | Verbose NSManagedObject API       |
enum PersistenceBackend: String {
    case swiftData = "swiftData"
    case coreData  = "coreData"

    /// Instantiates the concrete provider for this backend.
    ///
    /// Calling this is the **only** place in the codebase that names the concrete types.
    /// All consumers depend only on `PersistenceProviding`.
    @MainActor
    func makeProvider() -> any PersistenceProviding {
        switch self {
        case .swiftData:
            let stack = SwiftDataStack()
            return SwiftDataPersistenceProvider(modelContainer: stack.container)
        case .coreData:
            let stack = CoreDataStack()
            return CoreDataPersistenceProvider(stack: stack)
        }
    }
}
