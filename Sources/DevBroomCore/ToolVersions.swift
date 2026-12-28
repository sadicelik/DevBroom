import Darwin
import Foundation

/// A command-line tool that keeps its old versions after an update.
struct VersionedTool: Sendable {
    let name: String
    /// A link that leads into the version in use.
    let current: URL
    /// Folders whose direct children are versions; an inner folder comes before the one around it.
    let folders: [URL]
}

struct OldToolVersion {
    let tool: String
    let version: String
    let url: URL
}

/// Installed versions older than the one in use, without those a running program was started from
/// or another tool uses.
/// Fails closed: nothing for a tool whose current version can't be read, and nothing at all without a process list.
func oldToolVersions(_ tools: [VersionedTool], running: [String]) -> [OldToolVersion] {
    guard !running.isEmpty else { return [] }
    let inUsePaths = (running.map { URL(fileURLWithPath: $0) } + tools.map(\.current)).map { $0.resolvingSymlinksInPath().pathComponents }
    return tools.flatMap { tool -> [OldToolVersion] in
        guard FileManager.default.fileExists(atPath: tool.current.path) else { return [] }
        let current = tool.current.resolvingSymlinksInPath().pathComponents
        let name = tool.folders.lazy.map { $0.resolvingSymlinksInPath().pathComponents }
            .first { current.count > $0.count && current.starts(with: $0) }.map { current[$0.count] }
        guard let inUse = name.flatMap(parseToolVersion) else { return [] }
        return tool.folders.flatMap { folder in
            ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).compactMap { name in
                let url = folder.appending(path: name)
                guard let version = parseToolVersion(name), compareVersions(version, inUse) < 0,
                      (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == false else { return nil }
                let path = url.resolvingSymlinksInPath().pathComponents
                guard !inUsePaths.contains(where: { $0.starts(with: path) }) else { return nil }
                return OldToolVersion(tool: tool.name, version: version.map(String.init).joined(separator: "."), url: url)
            }
        }
    }
}

/// "2.1.358", "2.1.358@2e91…" and "0.180.0-aarch64-apple-darwin"; nil for anything else.
/// A pre-release counts as its release, so it is never "older" than it.
private func parseToolVersion(_ name: String) -> [Int]? {
    guard let m = name.wholeMatch(of: /(\d+(?:\.\d+)+)(?:[-@].*)?/) else { return nil }
    let parts = m.1.split(separator: ".").map { Int($0) }
    return parts.contains(nil) ? nil : parts.compactMap { $0 }
}

/// Paths of the programs running now, as far as macOS tells; empty if it does not.
public func runningPrograms() -> [String] {
    var pids = [pid_t](repeating: 0, count: Int(max(proc_listallpids(nil, 0), 0)) + 64)  // room for new ones
    let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
    guard count > 0 else { return [] }
    var buffer = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
    return pids.prefix(Int(count)).compactMap { pid in
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        return length > 0 ? String(decoding: buffer.prefix(Int(length)), as: UTF8.self) : nil
    }
}
