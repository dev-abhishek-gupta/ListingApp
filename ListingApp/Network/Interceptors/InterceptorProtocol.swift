//
//  InterceptorProtocol.swift
//  ListingApp
//

import Foundation

/// A hook inserted into the network pipeline.
/// `intercept` runs before the request is dispatched (can mutate headers, add auth, etc.).
/// `didReceive` runs after a response or error arrives (logging, token refresh, etc.).
protocol InterceptorProtocol: Sendable {

    /// Called before the request is sent. Return a (potentially modified) URLRequest.
    func intercept(request: URLRequest, endpoint: EndpointProtocol) async throws -> URLRequest

    /// Called after a response or error is received. Used for logging and post-processing.
    func didReceive(response: URLResponse?,
                    data: Data?,
                    for request: URLRequest,
                    error: Error?) async
}

// MARK: - Default no-op after-hook

extension InterceptorProtocol {
    func didReceive(response: URLResponse?,
                    data: Data?,
                    for request: URLRequest,
                    error: Error?) async {}
}
