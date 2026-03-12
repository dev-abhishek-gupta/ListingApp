//
//  NetworkError.swift
//  ListingApp
//

import Foundation

enum NetworkError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case statusCode(Int, Data?)
    case noData
    case decodingFailure(Error)
    case cancelled
    case timeout
    case noInternetConnection
    case maxRetriesExceeded
    case underlying(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "The URL was malformed."
        case .invalidResponse:
            return "The server returned an invalid response."
        case .statusCode(let code, _):
            return "HTTP error \(code)."
        case .noData:
            return "No data was returned."
        case .decodingFailure(let error):
            return "Decoding failed: \(error.localizedDescription)"
        case .cancelled:
            return "Request was cancelled."
        case .timeout:
            return "Request timed out."
        case .noInternetConnection:
            return "No internet connection."
        case .maxRetriesExceeded:
            return "Maximum retry attempts exceeded."
        case .underlying(let error):
            return error.localizedDescription
        }
    }
}
