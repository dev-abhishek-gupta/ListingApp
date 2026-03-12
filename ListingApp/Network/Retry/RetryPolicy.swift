//
//  RetryPolicy.swift
//  ListingApp
//

import Foundation

// MARK: - Backoff strategy

enum BackoffStrategy {
    case constant(TimeInterval)
    case linear(TimeInterval)
    case exponential(base: TimeInterval)

    func delay(forAttempt attempt: Int) -> TimeInterval {
        switch self {
        case .constant(let t):
            return t
        case .linear(let t):
            return t * Double(attempt + 1)
        case .exponential(let base):
            return pow(base * 2.0, Double(attempt))
        }
    }
}

// MARK: - Retry policy

struct RetryPolicy {
    let maxAttempts: Int
    let backoffStrategy: BackoffStrategy

    /// Single attempt, no delay — suitable for non-idempotent or fast-fail operations.
    static let noRetry = RetryPolicy(maxAttempts: 1, backoffStrategy: .constant(0))

    /// Three attempts with exponential backoff (1s → 2s → 4s).
    static let `default` = RetryPolicy(maxAttempts: 3, backoffStrategy: .exponential(base: 1.0))

    init(maxAttempts: Int = 1, backoffStrategy: BackoffStrategy = .constant(0)) {
        self.maxAttempts = max(1, maxAttempts)
        self.backoffStrategy = backoffStrategy
    }

    func delay(forAttempt attempt: Int) -> TimeInterval {
        backoffStrategy.delay(forAttempt: attempt)
    }
}
