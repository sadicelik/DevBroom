import Foundation
import Testing
@testable import DevBroomCore

/// Caches inside Application Support, old Claude Code and Codex versions, and the swifterpm cache.
struct NewSourcesTests {
    let h: TempHome
    let old = Date(timeIntervalSince1970: 1_700_000_000), now = Date(timeIntervalSince1970: 1_800_000_000)
    init() throws { h = try TempHome() }

    private func u(_ p: String) -> URL { h.url.appending(path: p) }
    private func scan(apps: Set<String> = [], running: [String] = ["/sbin/launchd"]) -> FileScanners {
        FileScanners(locations: Locations(home: h.url), scanRoots: [h.url], now: now, cutoffDays: 14, runningBundleIDs: [],
                     runningAppNames: apps, runningPrograms: { running })
    }
    private func guardian(running: [String] = ["/sbin/launchd"]) -> RemovalGuard {
        RemovalGuard(locations: Locations(home: h.url), scanRoots: [h.url], runningPrograms: { running })
    }
    private func link(_ at: String, to: String) throws {
        try FileManager.default.createDirectory(at: u(at).deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: u(at).path, withDestinationPath: to)
    }
    private let support = "Library/Application Support"
    private let claude = ".local/share/claude/versions"
    private let codex = ".codex/packages/standalone"

    /// The layout Claude Code has on disk: plain files, and newer versions as links into `bundles`.
    private func makeClaude(current: String = "2.1.10") throws {
        for v in ["2.1.8", "2.1.9", "2.1.11"] { try h.make("\(claude)/\(v)") }
        for v in ["2.1.7", "2.1.10"] {
            try h.make("\(claude)/bundles/\(v)@abc.def/claude.app/Contents/MacOS/claude")
            try link("\(claude)/\(v)", to: "bundles/\(v)@abc.def/claude.app/Contents/MacOS/claude")
        }
        try link(".local/bin/claude", to: u("\(claude)/\(current)").path)
    }
    private func makeCodex() throws {
        for v in ["0.169.0", "0.179.0", "0.180.0-alpha.1"] { try h.make("\(codex)/releases/\(v)-aarch64-apple-darwin/bin/codex") }
        try link("\(codex)/current", to: u("\(codex)/releases/0.179.0-aarch64-apple-darwin").path)
    }

    // MARK: caches inside apps

    @Test func appCachesInApplicationSupport() throws {
        try h.dir("\(support)/Code/Local Storage")
        for c in ["Cache", "CachedExtensionVSIXs", "Service Worker", "User"] { try h.make("\(support)/Code/\(c)/f", bytes: 11_000_000, modified: old) }
        try h.make("\(support)/Code/Code Cache/f", bytes: 1_000_000)              // too small to list
        try h.make("\(support)/Battle.net/Cache/f", bytes: 11_000_000)            // not a Chromium app
        try h.dir("\(support)/Google/Chrome/Default/Local Storage")
        try h.make("\(support)/Google/Chrome/Default/Cache/f", bytes: 11_000_000) // a browser profile
        try h.dir("\(support)/com.apple.x/Local Storage")
        try h.make("\(support)/com.apple.x/Cache/f", bytes: 11_000_000)
        let items = try scan().appCaches().items
        #expect(Set(items.map(\.name)) == ["VS Code · cache", "VS Code · saved extension installers"])
        #expect(items.allSatisfy { defaultTicked($0, now: now, cutoffDays: 14) })
        let open = try scan(apps: ["code"]).appCaches().items
        #expect(open.count == 2 && open.allSatisfy { $0.tags.contains(.appRunning) && !defaultTicked($0, now: now, cutoffDays: 14) })
    }

    @Test func anAppFolderNamedByBundleIDIsMatchedToo() throws {
        try h.dir("\(support)/com.acme.Foo/Local Storage")
        try h.make("\(support)/com.acme.Foo/Cache/f", bytes: 11_000_000, modified: old)
        let scanner = FileScanners(locations: Locations(home: h.url), scanRoots: [h.url], now: now, cutoffDays: 14,
                                   runningBundleIDs: ["com.acme.Foo"], runningAppNames: ["foo"])
        #expect(try scanner.appCaches().items.map(\.tags) == [[.appRunning]])
    }

    @Test func guardAllowsOnlyTheNamedCacheFolders() throws {
        try h.dir("\(support)/discord/Local Storage"); try h.dir("Documents/Cache")
        for c in ["Cache", "Code Cache", "CachedData", "CachedExtensionVSIXs"] {
            try h.dir("\(support)/discord/\(c)")
            #expect(guardian().allows(u("\(support)/discord/\(c)")), "\(c)")
        }
        try h.dir("\(support)/Battle.net/Cache"); try h.dir("\(support)/com.apple.x/Local Storage"); try h.dir("\(support)/com.apple.x/Cache")
        try h.dir("\(support)/Local Storage"); try h.dir("\(support)/Cache")
        try h.dir("\(support)/discord/Cache/Cache_Data"); try h.dir("\(support)/discord/Service Worker")
        for p in ["discord", "discord/Local Storage", "discord/Service Worker", "discord/Cache/Cache_Data", "Battle.net/Cache", "com.apple.x/Cache", "Cache"] {
            #expect(!guardian().allows(u("\(support)/\(p)")), "\(p)")
        }
        try link("\(support)/evil", to: u("Documents").path)
        try h.dir("Documents/Local Storage")
        #expect(!guardian().allows(u("\(support)/evil/Cache")))
    }

    @Test func everyCacheOfOneAppCanGoInOneClean() async throws {
        try h.dir("\(support)/discord/Local Storage")
        for c in ["Cache", "Code Cache"] { try h.make("\(support)/discord/\(c)/f", bytes: 11_000_000) }
        let items = try scan().appCaches().items
        let report = await cleaner().clean(items) { _, _ in }
        #expect(items.count == 2 && report.failures.isEmpty && report.trashedItems.count == 2)
    }

    // MARK: old tool versions

    @Test func onlyVersionsOlderThanTheCurrentOneAreListed() throws {
        try makeClaude(); try makeCodex()
        let items = try scan().oldTools().items
        #expect(Set(items.map(\.name)) == ["Claude Code 2.1.7", "Claude Code 2.1.8", "Claude Code 2.1.9", "Codex 0.169.0"])
        #expect(items.allSatisfy { $0.kind == .redownload && !$0.isGroupTickable && !defaultTicked($0, now: now, cutoffDays: 14) })
    }

    @Test func aRunningOldVersionIsKept() throws {
        try makeClaude(); try makeCodex()
        let running = [u("\(claude)/2.1.8").path, u("\(claude)/bundles/2.1.7@abc.def/claude.app/Contents/MacOS/claude").path,
                       u("\(codex)/releases/0.169.0-aarch64-apple-darwin/bin/codex").path]
        #expect(try scan(running: running).oldTools().items.map(\.name) == ["Claude Code 2.1.9"])
        #expect(!guardian(running: running).allows(u("\(claude)/2.1.8")))
        #expect(!guardian(running: running).allows(u("\(claude)/bundles/2.1.7@abc.def")))
    }

    @Test func aVersionAnotherToolUsesIsKept() throws {
        try makeCodex()
        try link(".codex/packages/app-server-daemon/current", to: "../standalone/releases/0.169.0-aarch64-apple-darwin")
        #expect(try scan().oldTools().items.isEmpty)
        #expect(!guardian().allows(u("\(codex)/releases/0.169.0-aarch64-apple-darwin")))
    }

    @Test func nothingIsListedWhenTheCurrentVersionIsUnknown() throws {
        try makeClaude(current: "9.9.9")  // a broken link
        #expect(try scan().oldTools().items.isEmpty)
        try FileManager.default.removeItem(at: u(".local/bin/claude"))
        #expect(try scan().oldTools().items.isEmpty)
        try h.make("elsewhere/9.9.9")  // installed some other way
        try link(".local/bin/claude", to: u("elsewhere/9.9.9").path)
        #expect(try scan().oldTools().items.isEmpty)
        #expect(!guardian().allows(u("\(claude)/2.1.8")))
    }

    @Test func nothingIsListedWhenRunningProgramsAreUnknown() throws {
        try makeClaude()
        #expect(try scan(running: []).oldTools().items.isEmpty)
        #expect(!guardian(running: []).allows(u("\(claude)/2.1.8")))
    }

    @Test func guardRefusesEverythingButOldVersions() throws {
        try makeClaude(); try makeCodex()
        #expect(guardian().allows(u("\(claude)/2.1.8")))
        #expect(guardian().allows(u("\(claude)/bundles/2.1.7@abc.def")))
        for p in ["", "/2.1.7", "/2.1.10", "/2.1.11", "/bundles", "/bundles/2.1.10@abc.def", "/bundles/2.1.7@abc.def/claude.app"] {
            #expect(!guardian().allows(u(claude + p)), "\(p)")
        }
        for p in ["", "/current", "/releases", "/releases/0.179.0-aarch64-apple-darwin", "/releases/0.180.0-alpha.1-aarch64-apple-darwin"] {
            #expect(!guardian().allows(u(codex + p)), "\(p)")
        }
        // An update or downgrade between scan and clean is noticed.
        try FileManager.default.removeItem(at: u(".local/bin/claude"))
        try link(".local/bin/claude", to: u("\(claude)/2.1.8").path)
        #expect(!guardian().allows(u("\(claude)/2.1.8")))
    }

    @Test func aBundlesLinkGoesWithIt() async throws {
        try makeClaude()
        let item = try #require(try scan().oldTools().items.first { $0.name == "Claude Code 2.1.7" })
        let report = await cleaner().clean([item]) { _, _ in }
        #expect(report.failures.isEmpty && report.trashedItems.count == 2)
        #expect(try Set(FileManager.default.contentsOfDirectory(atPath: u(claude).path)) == ["2.1.8", "2.1.9", "2.1.10", "2.1.11", "bundles"])
        #expect(FileManager.default.fileExists(atPath: u(".local/bin/claude").path))
    }

    @Test func runningProgramsIncludeThisOne() {
        let me = URL(fileURLWithPath: ProcessInfo.processInfo.arguments[0]).resolvingSymlinksInPath().lastPathComponent
        #expect(runningPrograms().contains { $0.hasSuffix("/" + me) })
    }

    // MARK: swifterpm

    @Test func swifterpmIsARedownload() throws {
        try h.make(".cache/swifterpm/sources/f", modified: old)
        let items = try scan().packageCaches().items
        #expect(items.map(\.name) == ["swifterpm"])
        #expect(items.allSatisfy { !defaultTicked($0, now: now, cutoffDays: 14) })
        #expect(!guardian().allows(u(".cache/swifterpm/sources")))
    }

    private struct NoRunner: CommandRunner {
        func run(_ executable: URL, _ args: [String]) async throws -> (status: Int32, stdout: String) { (1, "") }
    }
    /// "Trashes" into a folder of the fake home, never the real Trash.
    private func cleaner() -> Cleaner {
        let bin = u("bin")
        return Cleaner(removalGuard: guardian(), runner: NoRunner(), home: h.url) { url in
            try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
            let to = bin.appending(path: UUID().uuidString)
            try FileManager.default.moveItem(at: url, to: to)
            return to
        }
    }
}
