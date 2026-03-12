//
//  AuthInterceptor.swift
//  ListingApp
//

import Foundation

/// Injects a Bearer token Authorization header only for endpoints that set `requiresAuthentication = true`.
final class AuthInterceptor: InterceptorProtocol, @unchecked Sendable {

    private let tokenProvider: @Sendable () -> String?

    /// Convenience initialiser for a static token.
    init(token: String) {
        self.tokenProvider = { token }
    }

    /// Designated initialiser accepting a closure — allows dynamic token retrieval (e.g. from Keychain).
    init(tokenProvider: @escaping @Sendable () -> String?) {
        self.tokenProvider = tokenProvider
    }

    func intercept(request: URLRequest, endpoint: EndpointProtocol) async throws -> URLRequest {
        guard endpoint.requiresAuthentication,
              let token = tokenProvider() else {
            return request
        }
        var modified = request
        modified.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return modified
    }
}
