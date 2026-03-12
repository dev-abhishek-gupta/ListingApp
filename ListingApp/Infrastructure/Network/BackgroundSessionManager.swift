//
//  BackgroundSessionManager.swift
//  ListingApp
//

import Foundation

/// Manages a `URLSession` with a background configuration for wishlist event uploads.
///
/// **Why a background session?**
/// When the user triggers many likes just before closing the app, a foreground session
/// may not finish before iOS suspends/terminates the process. A background session
/// keeps the upload task alive in a separate OS daemon (`nsurlsessiond`), re-launching
/// the app in background once the transfer completes.
///
/// **App-side requirements**
/// 1. Call `setBackgroundCompletionHandler(_:)` in
///    `application(_:handleEventsForBackgroundURLSession:completionHandler:)`.
/// 2. Add `BackgroundSessionManager.sessionIdentifier` to `Info.plist` under
///    `UIBackgroundModes` → `fetch` is NOT needed; the session itself handles re-launch.
///
/// **Upload flow**
/// 1. Serialise events to JSON → write to a temp file (background sessions require file uploads).
/// 2. Create `uploadTask(with:fromFile:)`.
/// 3. OS transfers the file; when done it calls `urlSessionDidFinishEvents(forBackgroundURLSession:)`.
/// 4. We call the stored completion handler so iOS knows we're done.
final class BackgroundSessionManager: NSObject, @unchecked Sendable {

    // MARK: - Constants

    static let sessionIdentifier = "com.listingapp.wishlist.background"

    // MARK: - Private

    private var completionHandler: (() -> Void)?
    private let lock = NSLock()

    // The session is lazy so we create it only when first needed.
    // `self` as delegate is safe because `BackgroundSessionManager` is long-lived
    // (owned by `AppAssembler`).
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: Self.sessionIdentifier)
        config.isDiscretionary = false          // Don't defer; user just liked an item
        config.sessionSendsLaunchEvents = true  // Re-launch app when transfer completes
        config.waitsForConnectivity = true      // Retry automatically when network returns
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    // MARK: - Public API

    /// Store the completion handler delivered by the system in
    /// `application(_:handleEventsForBackgroundURLSession:completionHandler:)`.
    func setBackgroundCompletionHandler(_ handler: @escaping () -> Void) {
        lock.withLock { completionHandler = handler }
    }

    /// Encode `events` as JSON, write to a temp file, and enqueue a background upload task.
    ///
    /// Returns immediately — the OS manages the actual transfer.
    /// The upload destination should be your batch wishlist endpoint.
    func uploadEventsInBackground(_ events: [WishlistSyncEvent], to url: URL) {
        guard !events.isEmpty else { return }

        let payload = WishlistBatchPayload(events: events)
        guard let data = try? JSONEncoder().encode(payload) else { return }

        // Background upload tasks require a file, not in-memory data.
        let tmpFile = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString + ".json")
        do {
            try data.write(to: tmpFile)
        } catch {
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let task = session.uploadTask(with: request, fromFile: tmpFile)
        task.taskDescription = tmpFile.path  // store path so we can clean up on completion
        task.resume()
    }
}

// MARK: - URLSessionDelegate

extension BackgroundSessionManager: URLSessionDelegate, URLSessionTaskDelegate {

    /// All background tasks for this session have finished.
    /// Call the stored completion handler so iOS can take a new snapshot of the UI.
    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        var handler: (() -> Void)?
        lock.withLock {
            handler = completionHandler
            completionHandler = nil
        }
        DispatchQueue.main.async { handler?() }
    }

    func urlSession(_ session: URLSession,
                    task: URLSessionTask,
                    didCompleteWithError error: Error?) {
        // Clean up the temp file created in uploadEventsInBackground(_:to:)
        if let filePath = task.taskDescription {
            try? FileManager.default.removeItem(atPath: filePath)
        }
    }
}

// MARK: - Payload

/// JSON body sent to the batch wishlist endpoint.
private struct WishlistBatchPayload: Encodable {
    struct EventPayload: Encodable {
        let eventId: String
        let itemId: String
        let action: String
        let timestamp: Date
    }
    let events: [EventPayload]

    init(events: [WishlistSyncEvent]) {
        self.events = events.map {
            EventPayload(eventId: $0.id, itemId: $0.itemId,
                         action: $0.action.rawValue, timestamp: $0.timestamp)
        }
    }
}
