//
//  ConsoleLogger.swift
//  ListingApp
//

import Foundation

struct ConsoleLogger: AppLogging {
    func log(_ message: String,
             level: LogLevel,
             file: String,
             function: String,
             line: Int) {
        let filename = URL(fileURLWithPath: file).lastPathComponent
        let timestamp = ISO8601DateFormatter().string(from: Date())
        print("[\(timestamp)] [\(level.label)] \(filename):\(line) \(function) — \(message)")
    }
}
