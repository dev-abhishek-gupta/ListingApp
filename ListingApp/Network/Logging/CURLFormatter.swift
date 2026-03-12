//
//  CURLFormatter.swift
//  ListingApp
//

import Foundation

/// Converts a URLRequest into a complete, copy-pasteable cURL command string.
struct CURLFormatter {

    static func format(_ request: URLRequest) -> String {
        guard let url = request.url else { return "curl # (invalid URL)" }

        var components: [String] = ["curl -v"]

        // Method (only add -X for non-GET requests)
        if let method = request.httpMethod, method != "GET" {
            components.append("-X \(method)")
        }

        // Headers (sorted for deterministic output)
        request.allHTTPHeaderFields?
            .sorted { $0.key < $1.key }
            .forEach { key, value in
                let safeValue = value.replacingOccurrences(of: "\"", with: "\\\"")
                components.append("-H \"\(key): \(safeValue)\"")
            }

        // Body
        if let body = request.httpBody,
           let bodyString = String(data: body, encoding: .utf8) {
            let safeBody = bodyString.replacingOccurrences(of: "'", with: "'\\''")
            components.append("-d '\(safeBody)'")
        }

        // URL (last, as curl convention)
        components.append("\"\(url.absoluteString)\"")

        return components.joined(separator: " \\\n  ")
    }
}
