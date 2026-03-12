//
//  Cancellable.swift
//  ListingApp
//

import Foundation

// MARK: - Protocol

protocol Cancellable {
    func cancel()
}

// MARK: - Type-erased implementation

final class AnyCancellable: Cancellable {
    private let cancelBlock: () -> Void

    init(_ cancel: @escaping () -> Void) {
        cancelBlock = cancel
    }

    func cancel() {
        cancelBlock()
    }
}
