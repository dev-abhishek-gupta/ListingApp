//
//  LoggingInterceptor.swift
//  ListingApp
//

import Foundation

/// Feeds every request and response into `NetworkLogger`.
final class LoggingInterceptor: InterceptorProtocol, @unchecked Sendable {

    private let logger: NetworkLogger

    init(logger: NetworkLogger) {
        self.logger = logger
    }

    func intercept(request: URLRequest, endpoint: EndpointProtocol) async throws -> URLRequest {
        logger.logRequest(request)
        return request
    }

    func didReceive(response: URLResponse?,
                    data: Data?,
                    for request: URLRequest,
                    error: Error?) async {
        if let error {
            logger.logError(error, for: request)
        } else if let http = response as? HTTPURLResponse {
            logger.logResponse(http, data: data, for: request)
        }
    }
}
