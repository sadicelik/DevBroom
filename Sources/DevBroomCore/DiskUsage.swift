import Foundation

/// What fills the disk besides DevBroom's own finds. Shown for information, never cleaned.
public enum DiskPart: String, CaseIterable, Codable, Sendable {
    case applications, files, macOS

    public var title: String {
        switch self {
        case .applications: "Applications"
        case .files: "Your files"
        case .macOS: "macOS"
        }
    }
}

public struct DiskMeasurer: Sendable {
    let home: URL
    let scanRoots: [URL]
    public init(home: URL, scanRoots: [URL]) { self.home = home; self.scanRoots = scanRoots }

    /// Top-level home folders that are not "Your files".
    private static let notFiles: Set<String> = ["Library", ".Trash", "Applications"]

    public func measure(_ part: DiskPart) throws -> Int64 {
        switch part {
        case .applications:
            return try [URL(fileURLWithPath: "/Applications"), home.appending(path: "Applications")]
                .reduce(0) { $0 + (try folderStats($1).allocatedBytes) }
        case .files:
            return try fileFolders().reduce(0) { $0 + (try folderStats($1, skipping: photoLibraries()).allocatedBytes) }
        case .macOS:
            return ["/", "/System/Volumes/Preboot", "/System/Volumes/VM"].reduce(0) { $0 + (usedBytes(ofVolume: $1) ?? 0) }
        }
    }

    /// How much of `items` lies inside "Your files", so it is not counted there and as found.
    public func bytesInFiles(_ items: [CleanItem]) -> Int64 {
        let prefix = home.standardizedFileURL.path + "/"
        return items.reduce(0) { sum, item in
            guard case .trash(let url) = item.method, url.path.hasPrefix(prefix),
                  let top = url.path.dropFirst(prefix.count).split(separator: "/").first,
                  !Self.notFiles.contains(String(top)) else { return sum }
            return sum + item.sizeBytes
        }
    }

    private func fileFolders() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(atPath: home.path)
            .filter { !Self.notFiles.contains($0) }
            .map { home.appending(path: $0) }
            .filter { !["Desktop", "Documents", "Downloads"].contains($0.lastPathComponent) || isScanned($0) }
    }

    /// macOS asks before an app reads these folders, so only go where the project scan already goes.
    private func isScanned(_ folder: URL) -> Bool {
        let f = folder.standardizedFileURL.path + "/"
        return scanRoots.contains { root in
            let r = root.standardizedFileURL.path + "/"
            return f.hasPrefix(r) || r.hasPrefix(f)
        }
    }

    /// Reading inside a photo library needs a permission of its own; its size stays in Other.
    private func photoLibraries() -> Set<String> {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: home.appending(path: "Pictures").path)) ?? []
        return Set(names.filter { $0.hasSuffix(".photoslibrary") })
    }

    /// Space used by this one volume; volumes on a disk share their free space, so total minus free is not it.
    private func usedBytes(ofVolume path: String) -> Int64? {
        var list = attrlist()
        list.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        list.volattr = attrgroup_t(ATTR_VOL_INFO) | attrgroup_t(ATTR_VOL_SPACEUSED)
        var buffer = [UInt8](repeating: 0, count: 12)  // UInt32 length, then Int64 bytes
        guard getattrlist(path, &list, &buffer, buffer.count, 0) == 0 else { return nil }
        return buffer.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 4, as: Int64.self) }
    }
}

/// Splits the used space not found by DevBroom. Always adds up: what is unknown is `other`,
/// and sizes that no longer fit are cut.
public func diskShares(used: Int64, found: Int64, measured: [DiskPart: Int64]) -> (parts: [DiskPart: Int64], other: Int64) {
    var left = max(used - found, 0)
    var parts: [DiskPart: Int64] = [:]
    for part in DiskPart.allCases {
        guard let size = measured[part] else { continue }
        parts[part] = min(size, left)
        left -= min(size, left)
    }
    return (parts, left)
}
