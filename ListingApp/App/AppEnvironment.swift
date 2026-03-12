//
//  AppEnvironment.swift
//  ListingApp
//

import Foundation

/// Typed environment enum providing per-configuration base URLs and credentials.
/// Resolved once at compile time via preprocessor flags.
///
/// To add a Staging build configuration in Xcode:
///   1. Product → Scheme → Edit Scheme → Add "STAGING" to "Swift Flags" under Build
///   2. Or add `OTHER_SWIFT_FLAGS = -DSTAGING` to the Staging xcconfig
enum AppEnvironment {
    case development
    case staging
    case production

    static var current: AppEnvironment {
        #if DEBUG
        return .development
        #elseif STAGING
        return .staging
        #else
        return .production
        #endif
    }

    var baseURL: URL {
        switch self {
        case .development:
            return URL(string: "https://dev-api.listingapp.com/v1")!
        case .staging:
            return URL(string: "https://staging-api.listingapp.com/v1")!
        case .production:
            return URL(string: "https://api.listingapp.com/v1")!
        }
    }

    /// API key injected by AuthInterceptor for authenticated requests.
    /// In production, read from an encrypted config or Keychain instead.
    var apiKey: String {
        switch self {
        case .development: return "dev-api-key-placeholder"
        case .staging:     return "staging-api-key-placeholder"
        case .production:  return "prod-api-key-placeholder"
        }
    }

    var isLoggingEnabled: Bool {
        switch self {
        case .development, .staging: return true
        case .production:            return false
        }
    }
}
