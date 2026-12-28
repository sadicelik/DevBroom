import AppKit
import DevBroomCore
import SwiftUI

extension CategoryGroup {
    var color: Color {
        switch self {
        case .xcode: .blue
        case .caches: .yellow
        case .projects: .green
        case .downloads: .purple
        }
    }

    var symbol: String {
        switch self {
        case .xcode: "hammer.fill"
        case .caches: "square.stack.3d.up.fill"
        case .projects: "folder.fill"
        case .downloads: "arrow.down.circle.fill"
        }
    }

    /// Readable on `color`: black on the two light ones.
    var symbolColor: Color { self == .caches || self == .projects ? .black : .white }
}

struct PopoverView: View {
    let model: AppModel
    @Environment(\.openSettings) private var openSettings
    /// Snapshot taken when the summary opens (spec section 4 rule 4): exactly these items are shown and cleaned.
    @State private var cleanSheet: (items: [CleanItem], recent: [String])?
    /// Height of the category list's content, so the panel fits it (up to a maximum) instead of a fixed size.
    @State private var listHeight: CGFloat = 300
    @State private var preparing = false

    var body: some View {
        // VStack, not Group: Group would forward onAppear/onDisappear to each swapped child.
        VStack {
            // A clean in progress or an undismissed report takes over the popover, also after reopening.
            if let sheet = cleanSheet ?? (model.isCleaning || model.lastReport != nil ? ([], []) : nil) {
                CleanSheet(model: model, items: sheet.items, recentlyUnticked: sheet.recent) { cleanSheet = nil }
            } else if !model.settings.guideSeen {
                GuideView(recentDays: model.settings.cutoffDays) { model.settings.guideSeen = true }
            } else {
                main
            }
        }
        .padding(12)
        .frame(width: 400)
        .background(FitWindow())
        .onAppear { model.popoverOpened() }
        .onDisappear {
            cleanSheet = nil
            model.popoverClosed()
        }
    }

    private var main: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            StorageBar(model: model)
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(CategoryGroup.allCases) { group in
                        let categories = model.results.filter { $0.id.group == group }
                        if !categories.isEmpty { GroupRow(model: model, group: group, categories: categories) }
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
            }
            .frame(height: min(listHeight, 520))
            Divider()
            HStack {
                Button {
                    guard !preparing, cleanSheet == nil else { return }  // ⌘⏎ key repeat: prepare the summary once
                    preparing = true
                    Task {
                        let recent = await model.recheckBeforeClean()
                        preparing = false
                        if model.isOpen, cleanSheet == nil { cleanSheet = (model.selectedItems, recent) }  // closed meanwhile: no summary
                    }
                } label: {
                    Text("Clean \(bytes(model.selectedBytes))").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)  // opens the summary; nothing is removed before Confirm
                .disabled(model.selectedItems.isEmpty || model.isCleaning || preparing)
                Button("Settings") {
                    openSettings()
                    SettingsWindow.bringToFront()
                }
                .keyboardShortcut(",", modifiers: .command)
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(bytes(model.selectedBytes)).font(.system(size: 30, weight: .bold)).monospacedDigit()
                HStack(spacing: 4) {
                    Text("ready to clean")
                    if let free = model.freeBytes { Text("· \(bytes(free)) free") }
                    scannedText
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            if model.isScanning { ProgressView().controlSize(.small) }
            Button { model.rescan() } label: { Image(systemName: "arrow.clockwise") }
                .buttonStyle(.borderless)
                .accessibilityLabel("Rescan")
                .help("Rescan")
                .keyboardShortcut("r", modifiers: .command)
                .disabled(model.isScanning)
        }
    }

    private static let ago: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f
    }()

    @ViewBuilder private var scannedText: some View {
        if model.isScanning {
            Text("· Scanning…")
        } else if let date = model.lastScanned {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                Text("· scanned " + (date > context.date.addingTimeInterval(-60) ? "just now"
                    : Self.ago.localizedString(for: date, relativeTo: context.date)))
            }
        }
    }
}

private struct StorageBar: View {
    let model: AppModel

    var body: some View {
        let total = Double(max(model.totalBytes ?? 1, 1))
        let free = Double(model.freeBytes ?? 0)
        let groups = CategoryGroup.allCases.map { group in
            let items = model.results.filter { $0.id.group == group }.flatMap(\.items)
            return (group: group, all: size(items), on: size(items.filter { model.selected.contains($0.id) }))
        }
        let other = max(total - free - groups.reduce(0) { $0 + $1.all }, 0)
        GeometryReader { g in
            // Ticked part of each group solid, the rest faded; the line marks where free space ends after cleaning.
            HStack(spacing: 0) {
                ForEach(groups, id: \.group) { s in
                    s.group.color.frame(width: g.size.width * s.on / total)
                    s.group.color.opacity(0.35).frame(width: g.size.width * (s.all - s.on) / total)
                }
                Color.gray.frame(width: g.size.width * other / total)
                Color.gray.opacity(0.2)
            }
            .overlay(alignment: .leading) {
                if model.selectedBytes > 0 {
                    Rectangle().fill(.primary).frame(width: 2)
                        .offset(x: g.size.width * max(total - free - Double(model.selectedBytes), 0) / total - 1)
                }
            }
        }
        .frame(height: 10)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .accessibilityElement()
        .accessibilityLabel("\(bytes(Int64(total - free))) used, \(bytes(Int64(free))) free")
    }

    private func size(_ items: [CleanItem]) -> Double { Double(items.reduce(0) { $0 + $1.sizeBytes }) }
}

/// Checkbox symbol for `items`: all, some or none selected.
@MainActor private func checkImage(_ items: [CleanItem], _ model: AppModel) -> String {
    let on = items.filter { model.selected.contains($0.id) }.count
    return on == 0 ? "square" : on == items.count ? "checkmark.square.fill" : "minus.square.fill"
}

private struct GroupRow: View {
    let model: AppModel
    let group: CategoryGroup
    let categories: [CategoryResult]
    @State private var isOpen = false

    var body: some View {
        let items = categories.flatMap(\.items)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Button { isOpen.toggle() } label: { label }
                    .buttonStyle(.plain)
                    .accessibilityValue(isOpen ? "expanded" : "collapsed")
                Button {
                    model.toggle(group: items)
                    if !items.contains(where: \.isGroupTickable) { isOpen = true }  // re-downloads are ticked one by one
                } label: {
                    Image(systemName: checkImage(items, model)).font(.system(size: 16)).foregroundStyle(.tint)
                        .frame(width: 24, height: 28).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(items.isEmpty)
                .accessibilityLabel("Select \(group.title)")
            }
            if isOpen {
                ForEach(categories) { CategoryRow(model: model, category: $0) }.padding(.leading, 4)
            }
        }
        .padding(8)
        .background(isOpen ? Color.primary.opacity(0.06) : .clear, in: RoundedRectangle(cornerRadius: 10))
    }

    private var label: some View {
        let ready = categories.flatMap(\.items).filter { model.selected.contains($0.id) }.reduce(Int64(0)) { $0 + $1.sizeBytes }
        return HStack(spacing: 10) {
            Image(systemName: group.symbol).foregroundStyle(group.symbolColor)
                .frame(width: 28, height: 28)
                .background(group.color, in: RoundedRectangle(cornerRadius: 7))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(group.title).fontWeight(.semibold)
                Text(ready > 0 ? "\(bytes(ready)) ready" : categories.count == 1 ? "1 category" : "\(categories.count) categories")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if model.isScanning, categories.contains(where: { $0.status == .notUpdated }) {
                ProgressView().controlSize(.mini).accessibilityLabel("Scanning \(group.title)")
            }
            Text(bytes(categories.reduce(0) { $0 + $1.sizeBytes })).monospacedDigit()
        }
        .contentShape(Rectangle())
    }
}

private struct CategoryRow: View {
    let model: AppModel
    let category: CategoryResult
    @State private var sort: ItemSort = .size
    @State private var query = ""
    /// nil until the owner opens or closes it: short categories start open.
    @State private var expanded: Bool?

    var body: some View {
        DisclosureGroup(isExpanded: Binding(get: { expanded ?? (category.items.count <= 10) }, set: { expanded = $0 })) {
            if category.items.count > 1 {
                HStack {
                    Picker("Sort", selection: $sort) {
                        ForEach(ItemSort.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.menu).fixedSize()
                    if category.items.count > 10 {
                        TextField("Search", text: $query).textFieldStyle(.roundedBorder)
                    }
                }
                .controlSize(.small)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 18)
            }
            let shown = arrange(category.items, by: sort, matching: category.items.count > 10 ? query : "")
            ForEach(shown) { ItemRow(model: model, item: $0) }.padding(.leading, 18)
            if shown.isEmpty, !category.items.isEmpty {
                Text("No matches").font(.caption).foregroundStyle(.secondary)
            }
        } label: {
            HStack(spacing: 6) {
                Button { model.toggle(category: category) } label: { Image(systemName: checkImage(category.items, model)).foregroundStyle(.tint) }
                    .buttonStyle(.plain)
                    .disabled(category.items.isEmpty)
                    .accessibilityLabel("Select all in \(category.id.title)")
                VStack(alignment: .leading, spacing: 1) {
                    Text(category.id.title)
                    caption
                }
                Spacer()
                if model.isScanning, category.status == .notUpdated {
                    ProgressView().controlSize(.mini).accessibilityLabel("Scanning \(category.id.title)")
                }
                Text(bytes(category.sizeBytes)).monospacedDigit()
            }
            .opacity(category.status.isUnavailable ? 0.5 : 1)
        }
        // A search typed while the row was large must not come back filtering later.
        .onChange(of: category.items.count > 10) { _, searchable in if !searchable { query = "" } }
    }

    @ViewBuilder private var caption: some View {
        if !category.items.isEmpty {
            Text([category.items.count == 1 ? "1 item" : "\(category.items.count) items", redownloadNote(category.items)]
                .compactMap { $0 }.joined(separator: " · "))
                .font(.caption).foregroundStyle(.secondary)
        }
        switch category.status {
        case .notUpdated: Text("not updated").font(.caption).foregroundStyle(.secondary)
        case .unavailable(let why): Text(why).font(.caption).foregroundStyle(.secondary)
        case .fresh: EmptyView()
        }
    }
}

private struct ItemRow: View {
    let model: AppModel
    let item: CleanItem

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Toggle(isOn: Binding(get: { model.selected.contains(item.id) }, set: { _ in model.toggle(item: item) })) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.name).lineLimit(1)
                    Text(details).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
            }
            .toggleStyle(.checkbox)
            Spacer()
            Text(bytes(item.sizeBytes)).monospacedDigit().foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .contextMenu {
            if case .trash(let url) = item.method {
                Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            }
            Button("Hide from DevBroom") { model.hide(item) }
        }
    }

    private var details: String {
        var parts = [item.detail].filter { !$0.isEmpty }
        if let d = item.lastUsed { parts.append("\(Int(Date().timeIntervalSince(d) / 86_400))d ago") }
        let tags: [(ItemTag, String)] = [(.recentlyUsed, "recently used"), (.appRunning, "app is running"), (.inUse, "in use")]
        if item.kind == .redownload { parts.append("re-download") }
        parts += tags.filter { item.tags.contains($0.0) }.map(\.1)
        return parts.joined(separator: " · ")
    }
}

private extension CategoryStatus {
    var isUnavailable: Bool { if case .unavailable = self { true } else { false } }
}
