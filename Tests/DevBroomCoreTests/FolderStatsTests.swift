import Foundation
import Testing
@testable import DevBroomCore

/// The layout of every macOS framework: links next to real folders.
@Test func filesAfterASymlinkAreStillCounted() throws {
    let home = try TempHome()
    defer { try? FileManager.default.removeItem(at: home.url) }
    let new = Date(timeIntervalSince1970: 1_900_000_000)
    for f in ["a", "b", "c"] {
        try home.make("App/\(f)/Versions/1/file", bytes: 409_600, modified: Date(timeIntervalSince1970: 1_000_000_000))
        try FileManager.default.createSymbolicLink(atPath: home.url.path + "/App/\(f)/Versions/Current", withDestinationPath: "1")
        try FileManager.default.createSymbolicLink(atPath: home.url.path + "/App/\(f)/Link", withDestinationPath: "Versions/Current/file")
        try home.make("App/\(f)/Versions/2/file", bytes: 409_600, modified: new)
        try home.make("App/\(f)/z/deep/file", bytes: 409_600)
    }
    try home.make("App/skipme", bytes: 409_600)  // a file with a skipped name must not hide its neighbours either
    try home.make("App/d/file", bytes: 409_600)
    let stats = try folderStats(home.url.appending(path: "App"), skipping: ["skipme"])
    #expect(stats.allocatedBytes == 10 * 409_600)
    #expect(stats.newestModification.map { $0 >= new } == true)
}

@Test func linkedFoldersAreNotCounted() throws {
    let home = try TempHome()
    defer { try? FileManager.default.removeItem(at: home.url) }
    try home.make("outside/big", bytes: 409_600)
    try home.make("in/file", bytes: 409_600)
    try FileManager.default.createSymbolicLink(at: home.url.appending(path: "in/link"), withDestinationURL: home.url.appending(path: "outside"))
    #expect(try folderStats(home.url.appending(path: "in")).allocatedBytes == 409_600)
}

/// Compares with `du`, which shares no code with DevBroom.
@Test func sizeMatchesDu() throws {
    let home = try TempHome()
    defer { try? FileManager.default.removeItem(at: home.url) }
    let newest = Date(timeIntervalSince1970: 1_900_000_000)
    for (i, folder) in ["Kit.framework/Versions/A", "Tool.app/Contents/MacOS", ".hidden/.deeper", "node_modules/pkg/lib"].enumerated() {
        for (j, name) in ["bin", ".dotfile", "a file with spaces", "é"].enumerated() {
            try home.make("root/\(folder)/\(name)", bytes: 1 + 70_000 * (4 * i + j))
        }
        try FileManager.default.createSymbolicLink(atPath: home.url.path + "/root/\(folder)/../Current", withDestinationPath: ".")
        try FileManager.default.createSymbolicLink(atPath: home.url.path + "/root/\(folder)/broken", withDestinationPath: "missing")
    }
    try home.make("root/z/last", bytes: 500_000, modified: newest)

    let du = Process(), pipe = Pipe()
    du.executableURL = URL(filePath: "/usr/bin/du")
    du.arguments = ["-sk", home.url.path + "/root"]
    du.standardOutput = pipe
    try du.run()
    let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    du.waitUntilExit()
    let expected = try #require(output.split(separator: "\t").first.flatMap { Int64($0) }) * 1024
    #expect(expected > 5_000_000)

    let stats = try folderStats(home.url.appending(path: "root"))
    #expect(stats.allocatedBytes == expected)
    #expect(stats.newestModification == newest)
}
