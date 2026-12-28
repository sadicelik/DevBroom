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
