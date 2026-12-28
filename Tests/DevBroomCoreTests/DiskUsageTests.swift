import Foundation
import Testing
@testable import DevBroomCore

@Suite struct DiskUsageTests {
    private func home(_ files: [String]) throws -> URL {
        let home = try TempHome()
        for f in files { try home.make(f, bytes: 409_600) }  // whole disk blocks, so allocated size equals length
        return home.url
    }

    @Test func filesLeaveOutLibraryTrashApplicationsAndPhotos() throws {
        let home = try home(["code/a", ".hidden/b", "Documents/c", "Library/x", ".Trash/x", "Applications/x",
                             "Pictures/Photos Library.photoslibrary/x", "Pictures/d"])
        defer { try? FileManager.default.removeItem(at: home) }
        #expect(try DiskMeasurer(home: home, scanRoots: [home]).measure(.files) == 4 * 409_600)
    }

    @Test func protectedFoldersAreOnlyMeasuredInsideTheScanRoots() throws {
        let home = try home(["code/a", "Documents/b", "Desktop/c", "Downloads/d"])
        defer { try? FileManager.default.removeItem(at: home) }
        #expect(try DiskMeasurer(home: home, scanRoots: [home.appending(path: "code")]).measure(.files) == 409_600)
        #expect(try DiskMeasurer(home: home, scanRoots: [home.appending(path: "Documents/work")]).measure(.files) == 2 * 409_600)
    }

    @Test func onlyFoundItemsAmongTheFilesAreTakenOff() {
        let home = URL(fileURLWithPath: "/Users/you")
        func item(_ path: String, _ size: Int64, _ method: RemovalMethod? = nil) -> CleanItem {
            CleanItem(id: path, category: .packageCaches, name: path, detail: "", sizeBytes: size, lastUsed: nil,
                      method: method ?? .trash(URL(fileURLWithPath: path)), tags: [])
        }
        let items = [item("/Users/you/code/app/node_modules", 5), item("/Users/you/.npm", 3),
                     item("/Users/you/Library/Caches/x", 100), item("runtime", 100, .simctlRuntime(identifier: "r"))]
        #expect(DiskMeasurer(home: home, scanRoots: []).bytesInFiles(items) == 8)
    }

    @Test func macOSUsesSomeSpace() throws {
        #expect(try DiskMeasurer(home: URL(fileURLWithPath: "/"), scanRoots: []).measure(.macOS) > 1_000_000_000)
    }

    @Test func sharesAlwaysAddUpToUsedSpace() {
        let s = diskShares(used: 100, found: 10, measured: [.applications: 40, .files: 20])
        #expect(s.parts == [.applications: 40, .files: 20] && s.other == 30)
        // Old or double-counted sizes never push the bar past the used space.
        let over = diskShares(used: 100, found: 30, measured: [.applications: 50, .files: 40, .macOS: 10])
        #expect(over.parts == [.applications: 50, .files: 20, .macOS: 0] && over.other == 0)
        #expect(diskShares(used: 5, found: 10, measured: [:]).other == 0)
    }
}
