import Testing
import Foundation
import DevBroomCore
@testable import DevBroom

@MainActor @Test func closingThePanelForgetsManualTicks() throws {
    let name = "AppModelTests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    func project(_ id: String, daysAgo: Double) -> CleanItem {
        CleanItem(id: id, category: .projectBuilds, name: id, detail: "", sizeBytes: 1,
                  lastUsed: Date().addingTimeInterval(-daysAgo * 86_400),
                  method: .trash(URL(fileURLWithPath: "/tmp/\(id)")), tags: [])
    }
    let old = project("old", daysAgo: 40), recent = project("recent", daysAgo: 1)
    let model = AppModel(demoSettings: AppSettings(defaults: defaults, registrar: { _ in }),
                         results: [CategoryResult(id: .projectBuilds, items: [old, recent], status: .fresh)],
                         freeBytes: 1, totalBytes: 2)
    #expect(model.selected == ["old"])

    model.toggle(group: [old, recent])
    #expect(model.selected == ["old", "recent"])
    model.popoverClosed()
    #expect(model.selected == ["old"])

    model.toggle(item: old)
    model.popoverClosed()
    #expect(model.selected == ["old"])
}
