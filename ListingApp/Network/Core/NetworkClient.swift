//
//  NetworkClient.swift
//  ListingApp
//

import Foundation
import Combine

/// URLSession-backed implementation of `NetworkClientProtocol`.
///
/// Design principles:
/// - All three surfaces (async, completion, Combine) delegate to the async `_request` method.
/// - The interceptor chain runs once per request, regardless of calling surface.
/// - Retry with backoff is applied at the async level; the other surfaces inherit it for free.
final class NetworkClient: NetworkClientProtocol, @unchecked Sendable {

    // MARK: - Properties

    private let session: URLSession
    private let interceptors: [any InterceptorProtocol]
    private let retryPolicy: RetryPolicy

    // MARK: - Init

    init(session: URLSession = .shared,
         interceptors: [any InterceptorProtocol] = [],
         retryPolicy: RetryPolicy = .noRetry) {
        self.session = session
        self.interceptors = interceptors
        self.retryPolicy = retryPolicy
    }

    // MARK: - Surface 1: async/await

    func request<T: Decodable>(_ endpoint: EndpointProtocol,
                               decoder: JSONDecoder) async throws -> T {
        var urlRequest = try endpoint.asURLRequest()
        urlRequest = try await applyBeforeInterceptors(urlRequest, endpoint: endpoint)

        var lastError: NetworkError = .underlying(URLError(.unknown))
        let maxAttempts = retryPolicy.maxAttempts

        for attempt in 0..<maxAttempts {
            if Task.isCancelled { throw NetworkError.cancelled }

            do {
                let (data, response) = try await session.data(for: urlRequest)
                let validatedData = try validate(data: data, response: response)
                let result: T = try decode(data: validatedData, decoder: decoder)
                await applyAfterInterceptors(urlRequest, response: response, data: data, error: nil)
                return result
            } catch let error as NetworkError {
                if case .cancelled = error { throw error }
                lastError = error
                await applyAfterInterceptors(urlRequest, response: nil, data: nil, error: error)

                if attempt < maxAttempts - 1 {
                    let delay = retryPolicy.delay(forAttempt: attempt)
                    if delay > 0 {
                        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    }
                }
            } catch {
                lastError = mapError(error)
                await applyAfterInterceptors(urlRequest, response: nil, data: nil, error: error)

                if attempt < maxAttempts - 1 {
                    let delay = retryPolicy.delay(forAttempt: attempt)
                    if delay > 0 {
                        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    }
                }
            }
        }

        throw maxAttempts > 1 ? NetworkError.maxRetriesExceeded : lastError
    }

    // MARK: - Surface 2: completion handler

    @discardableResult
    func request<T: Decodable>(_ endpoint: EndpointProtocol,
                               decoder: JSONDecoder,
                               completion: @escaping @Sendable (Result<T, NetworkError>) -> Void) -> any Cancellable {
        let task = Task {
            do {
                let result: T = try await request(endpoint, decoder: decoder)
                completion(.success(result))
            } catch let error as NetworkError {
                completion(.failure(error))
            } catch {
                completion(.failure(.underlying(error)))
            }
        }
        return AnyCancellable { task.cancel() }
    }

    // MARK: - Surface 3: Combine

    func requestPublisher<T: Decodable>(_ endpoint: EndpointProtocol,
                                        decoder: JSONDecoder) -> AnyPublisher<T, NetworkError> {
        Future { [weak self] promise in
            guard let self else {
                promise(.failure(.underlying(URLError(.unknown))))
                return
            }
            Task {
                do {
                    let result: T = try await self.request(endpoint, decoder: decoder)
                    promise(.success(result))
                } catch let error as NetworkError {
                    promise(.failure(error))
                } catch {
                    promise(.failure(.underlying(error)))
                }
            }
        }
        .eraseToAnyPublisher()
    }

    // MARK: - Private: Interceptor chain

    private func applyBeforeInterceptors(_ request: URLRequest,
                                          endpoint: EndpointProtocol) async throws -> URLRequest {
        var req = request
        for interceptor in interceptors {
            req = try await interceptor.intercept(request: req, endpoint: endpoint)
        }
        return req
    }

    private func applyAfterInterceptors(_ request: URLRequest,
                                         response: URLResponse?,
                                         data: Data?,
                                         error: Error?) async {
        for interceptor in interceptors {
            await interceptor.didReceive(response: response,
                                         data: data,
                                         for: request,
                                         error: error)
        }
    }

    // MARK: - Private: Validation + Decoding

    private func validate(data: Data, response: URLResponse) throws -> Data {
        guard let http = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw NetworkError.statusCode(http.statusCode, data)
        }
        return data
    }

    private func decode<T: Decodable>(data: Data, decoder: JSONDecoder) throws -> T {
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw NetworkError.decodingFailure(error)
        }
    }

    // MARK: - Private: Error mapping

    private func mapError(_ error: Error) -> NetworkError {
        if let networkError = error as? NetworkError { return networkError }
        let nsError = error as NSError
        switch nsError.code {
        case NSURLErrorCancelled:
            return .cancelled
        case NSURLErrorTimedOut:
            return .timeout
        case NSURLErrorNotConnectedToInternet,
             NSURLErrorNetworkConnectionLost:
            return .noInternetConnection
        default:
            return .underlying(error)
        }
    }
}
