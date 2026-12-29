import Foundation
import Testing

@testable import FridayCore

/// The core must also run on an iPhone, so it may not use Mac-only code.
@Test func coreUsesNoMacOnlyCode() throws {
    let macOnly = ["AppKit", "Cocoa", "ApplicationServices", "Carbon", "ScreenCaptureKit"]
    let project = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let core = project.appending(path: "Sources/FridayCore")

    let names = try FileManager.default.subpathsOfDirectory(atPath: core.path)
        .filter { $0.hasSuffix(".swift") }
    #expect(!names.isEmpty, "found no core files to check in \(core.path)")

    for name in names {
        let text = try String(contentsOf: core.appending(path: name), encoding: .utf8)
        for line in text.split(separator: "\n") {
            let words = line.split(whereSeparator: { " .\t".contains($0) }).map(String.init)
            guard let at = words.firstIndex(of: "import"), !line.hasPrefix("//") else { continue }
            let used = macOnly.filter { words[at...].contains($0) }
            #expect(used.isEmpty, "\(name) uses Mac-only code: \(line)")
        }
    }
}
