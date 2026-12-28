/// The panel's top-level rows: categories grouped by area.
public enum CategoryGroup: String, CaseIterable, Identifiable, Sendable {
    case xcode, caches, projects, downloads

    public var id: Self { self }

    public var title: String {
        switch self {
        case .xcode: "Xcode & Simulators"
        case .caches: "Caches"
        case .projects: "Projects"
        case .downloads: "Large downloads"
        }
    }

    public var categories: [CategoryID] { CategoryID.allCases.filter { $0.group == self } }
}

extension CategoryID {
    /// No `default`: a new category must be given a group.
    public var group: CategoryGroup {
        switch self {
        case .derivedData, .xcodeExtras, .deviceSupport, .simDevices, .simRuntimes: .xcode
        case .packageCaches, .appCaches, .oldExtensions, .oldTools: .caches
        case .projectBuilds, .nodeModules: .projects
        case .aiModels, .androidEmulators, .docker, .wallpaper: .downloads
        }
    }
}

extension CleanItem {
    /// One click on a group may select this item: it rebuilds itself and can be put back from the Trash.
    public var isGroupTickable: Bool { kind == .rebuilds && !method.isPermanent }
}

/// The selection after a click on a group's checkbox: adds its tickable items, or clears the whole group
/// when those are all selected already. Re-downloads are only ever selected one by one.
public func toggledGroup(_ items: [CleanItem], selected: Set<String>) -> Set<String> {
    let tickable = items.filter(\.isGroupTickable).map(\.id)
    return tickable.allSatisfy(selected.contains) ? selected.subtracting(items.map(\.id)) : selected.union(tickable)
}

/// Groups that lost at least one item in a clean, in panel order.
public func cleanedGroups(_ items: [CleanItem], outcomes: [String: ItemOutcome]) -> [CategoryGroup] {
    let cleaned = Set(items.filter {
        switch outcomes[$0.id] {
        case .trashed, .deleted: true
        case .alreadyGone, .failed, nil: false
        }
    }.map(\.category.group))
    return CategoryGroup.allCases.filter(cleaned.contains)
}

/// Says that `items` must be downloaded again after cleaning; nil when they all rebuild themselves.
/// Shown where the items' own rows are not: a closed category and the Clean summary.
public func redownloadNote(_ items: [CleanItem]) -> String? {
    guard items.contains(where: { $0.kind == .redownload }) else { return nil }
    return items.allSatisfy { $0.kind == .redownload } ? "re-download" : "includes re-downloads"
}
