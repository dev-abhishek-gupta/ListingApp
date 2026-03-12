//
//  NetworkLogger.swift
//  ListingApp
//

import Foundation

/// Debug-only, non-blocking network logger.
/// All output is gated behind `#if DEBUG` and `FeatureFlags.current.isNetworkLoggingEnabled`.
/// Dispatched on a background utility queue so it never blocks the calling thread.
final class NetworkLogger: Sendable {

    private let appLogger: any AppLogging
    private let isEnabled: Bool
    private let queue = DispatchQueue(label: "com.listingapp.networklogger", qos: .utility)

    init(appLogger: any AppLogging,
         isEnabled: Bool = FeatureFlags.current.isNetworkLoggingEnabled) {
        self.appLogger = appLogger
        self.isEnabled = isEnabled
    }

    // MARK: - Request

    func logRequest(_ request: URLRequest) {
        guard isEnabled else { return }
        queue.async { [weak self] in
            guard let self else { return }
            #if DEBUG
            let curl = CURLFormatter.format(request)
            self.appLogger.debug("⬆️ REQUEST\n\(curl)")
            #endif
        }
    }

    // MARK: - Response

    func logResponse(_ response: HTTPURLResponse, data: Data?, for request: URLRequest) {
        guard isEnabled else { return }
        queue.async { [weak self] in
            guard let self else { return }
            #if DEBUG
            let url = request.url?.absoluteString ?? "unknown"
            let status = response.statusCode
            let statusIcon = (200..<300).contains(status) ? "✅" : "⚠️"
            let bodyPreview: String
            if let data, let str = String(data: data, encoding: .utf8) {
                bodyPreview = String(str.prefix(500))
            } else {
                bodyPreview = "<binary or empty>"
            }
            let headers = response.allHeaderFields
                .compactMap { "\($0.key): \($0.value)" }
                .sorted()
                .joined(separator: "\n  ")
            self.appLogger.debug(
                """
                \(statusIcon) RESPONSE [\(status)] \(url)
                  Headers:
                  \(headers)
                  Body: \(bodyPreview)
                """
            )
            #endif
        }
    }

    // MARK: - Error

    func logError(_ error: Error, for request: URLRequest) {
        guard isEnabled else { return }
        queue.async { [weak self] in
            guard let self else { return }
            let url = request.url?.absoluteString ?? "unknown"
            self.appLogger.error("❌ ERROR \(url): \(error.localizedDescription)")
        }
    }
}
