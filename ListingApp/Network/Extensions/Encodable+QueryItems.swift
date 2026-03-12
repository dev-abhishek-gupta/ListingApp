//
//  Encodable+QueryItems.swift
//  ListingApp
//

import Foundation

extension Encodable {
    /// Encodes the receiver as a JSON dictionary then converts each key-value pair to a `URLQueryItem`.
    func toQueryItems() throws -> [URLQueryItem] {
        let data = try JSONEncoder().encode(self)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }
        return json
            .sorted { $0.key < $1.key }
            .compactMap { key, value -> URLQueryItem? in
                guard let stringValue = value as? CustomStringConvertible else { return nil }
                return URLQueryItem(name: key, value: stringValue.description)
            }
    }
}
