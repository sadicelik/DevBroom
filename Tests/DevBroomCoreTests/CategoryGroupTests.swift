import Testing
import Foundation
@testable import DevBroomCore

@Suite struct CategoryGroupTests {
    private func it(_ id: String, _ c: CategoryID, kind: CleanKind? = nil, method: RemovalMethod? = nil) -> CleanItem {
        CleanItem(id: id, category: c, name: id, detail: "", sizeBytes: 1, lastUsed: nil,
                  method: method ?? .trash(URL(fileURLWithPath: "/tmp/\(id)")), tags: [], kindOverride: kind)
    }

    @Test func groupsMatchTheSpec() {
        #expect(CategoryGroup.allCases.map(\.title) == ["Xcode & Simulators", "Caches", "Projects", "Large downloads"])
        #expect(Set(CategoryGroup.xcode.categories) == [.derivedData, .xcodeExtras, .deviceSupport, .simDevices, .simRuntimes])
        #expect(Set(CategoryGroup.caches.categories) == [.packageCaches, .appCaches, .oldExtensions, .oldTools])
        #expect(Set(CategoryGroup.projects.categories) == [.projectBuilds, .nodeModules])
        #expect(Set(CategoryGroup.downloads.categories) == [.aiModels, .androidEmulators, .docker, .wallpaper])
    }

    @Test func groupTickSkipsRedownloadsAndPermanentItems() {
        let items = [it("npm", .packageCaches), it("maven", .packageCaches, kind: .redownload),
                     it("sim", .simRuntimes, method: .simctlRuntime(identifier: "r")),
                     it("odd", .derivedData, method: .dockerPrune)]
        #expect(toggledGroup(items, selected: ["other"]) == ["other", "npm"])
    }

    @Test func redownloadOnlyGroupSelectsNothing() {
        #expect(toggledGroup([it("model", .aiModels)], selected: []) == [])
        #expect(toggledGroup([it("model", .aiModels)], selected: ["model"]) == [])
    }

    @Test func handTickedRedownloadIsKeptThenCleared() {
        let items = [it("a", .derivedData), it("b", .deviceSupport)]
        let first = toggledGroup(items, selected: ["b"])
        #expect(first == ["a", "b"])
        #expect(toggledGroup(items, selected: first) == [])
    }

    @Test func sweepShowsOnlyGroupsThatWereCleaned() {
        let items = [it("model", .aiModels), it("dd", .derivedData), it("cache", .appCaches)]
        let outcomes: [String: ItemOutcome] = ["model": .deleted(bytes: 1), "dd": .trashed(bytes: 1), "cache": .failed("no")]
        #expect(cleanedGroups(items, outcomes: outcomes) == [.xcode, .downloads])
        #expect(cleanedGroups([it("cache", .appCaches)], outcomes: outcomes) == [])
        #expect(cleanedGroups([it("gone", .appCaches)], outcomes: ["gone": .alreadyGone]) == [])
    }

    @Test func redownloadsAreNamedForAWholeCategory() {
        let npm = it("npm", .packageCaches), maven = it("maven", .packageCaches, kind: .redownload)
        #expect(redownloadNote([npm]) == nil)
        #expect(redownloadNote([]) == nil)
        #expect(redownloadNote([maven]) == "re-download")
        #expect(redownloadNote([npm, maven]) == "includes re-downloads")
    }
}
