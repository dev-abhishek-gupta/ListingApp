//
//  NetworkClientProtocol.swift
//  ListingApp
//

import Foundation
import Combine

/// Three-surface network client protocol.
/// All surfaces share one underlying implementation — retry, interceptors, and error mapping
/// run exactly once regardless of which calling convention the consumer uses.
protocol NetworkClientProtocol: Sendable {

    // MARK: Surface 1 — async/await (primary)

    func request<T: Decodable>(_ endpoint: EndpointProtocol,
                               decoder: JSONDecoder) async throws -> T

    // MARK: Surface 2 — completion handler (UIKit / callback compatibility)

    @discardableResult
    func request<T: Decodable>(_ endpoint: EndpointProtocol,
                               decoder: JSONDecoder,
                               completion: @escaping @Sendable (Result<T, NetworkError>) -> Void) -> any Cancellable

    // MARK: Surface 3 — Combine publisher

    func requestPublisher<T: Decodable>(_ endpoint: EndpointProtocol,
                                        decoder: JSONDecoder) -> AnyPublisher<T, NetworkError>
}

// MARK: - Convenience overloads (default JSONDecoder)

extension NetworkClientProtocol {

    func request<T: Decodable>(_ endpoint: EndpointProtocol) async throws -> T {
        try await request(endpoint, decoder: JSONDecoder())
    }

    @discardableResult
    func request<T: Decodable>(_ endpoint: EndpointProtocol,
                               completion: @escaping @Sendable (Result<T, NetworkError>) -> Void) -> any Cancellable {
        request(endpoint, decoder: JSONDecoder(), completion: completion)
    }

    func requestPublisher<T: Decodable>(_ endpoint: EndpointProtocol) -> AnyPublisher<T, NetworkError> {
        requestPublisher(endpoint, decoder: JSONDecoder())
    }
}
