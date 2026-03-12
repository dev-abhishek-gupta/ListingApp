//
//  OSLogger.swift
//  ListingApp
//

import Foundation
import os

struct OSLoggerImpl: AppLogging {

    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.listingapp",
        category: "App"
    )

    func log(_ message: String,
             level: LogLevel,
             file: String,
             function: String,
             line: Int) {
        let filename = URL(fileURLWithPath: file).lastPathComponent
        let entry = "\(filename):\(line) \(function) — \(message)"
        switch level {
        case .debug:   logger.debug("\(entry, privacy: .public)")
        case .info:    logger.info("\(entry, privacy: .public)")
        case .warning: logger.warning("\(entry, privacy: .public)")
        case .error:   logger.error("\(entry, privacy: .public)")
        }
    }
}
