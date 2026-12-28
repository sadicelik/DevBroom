import Foundation

public struct Locations: Sendable {
    public let home: URL
    public init(home: URL) { self.home = home }

    private func h(_ path: String) -> URL { home.appendingPathComponent(path) }

    public var caches: URL { h("Library/Caches") }
    public var applicationSupport: URL { h("Library/Application Support") }
    /// Folders that Chromium-based apps (VS Code, Discord, ...) fill in Application Support and recreate by themselves.
    static let appCacheFolders = ["Cache": "cache", "Code Cache": "code cache", "CachedData": "compiled code",
                                  "CachedExtensionVSIXs": "saved extension installers"]
    /// Such an app's own folder: it has `Local Storage`, which DevBroom never removes.
    static func isChromiumApp(_ folder: URL) -> Bool {
        let name = folder.lastPathComponent
        return !name.hasPrefix(".") && !name.lowercased().hasPrefix("com.apple.") && name != "AddressBook"  // asks for Contacts
            && FileManager.default.fileExists(atPath: folder.appending(path: "Local Storage").path)
    }
    /// Claude Code's newer versions are links into `bundles`.
    var claudeVersions: URL { h(".local/share/claude/versions") }
    var versionedTools: [VersionedTool] {
        [VersionedTool(name: "Claude Code", current: h(".local/bin/claude"),
                       folders: [claudeVersions.appending(path: "bundles"), claudeVersions])]
            + [("Codex", "standalone"), ("Codex app server", "app-server-daemon")].map { name, folder in
                VersionedTool(name: name, current: h(".codex/packages/\(folder)/current"), folders: [h(".codex/packages/\(folder)/releases")])
            }
    }
    public var derivedData: URL { h("Library/Developer/Xcode/DerivedData") }
    public var deviceSupportFolders: [URL] {
        ["iOS", "watchOS", "tvOS", "visionOS"].map { h("Library/Developer/Xcode/\($0) DeviceSupport") }
    }
    public var wallpaperVideos: URL { h("Library/Application Support/com.apple.wallpaper/aerials/videos") }
    public var huggingFaceHub: URL { h(".cache/huggingface/hub") }
    /// LM Studio keeps models as `<publisher>/<model>` folders; one item per model.
    public var lmStudioModels: [URL] { [h(".lmstudio/models"), h(".cache/lm-studio/models")] }
    /// Ollama models share blobs, so the whole folder is one item.
    public var ollamaModels: URL { h(".ollama/models") }
    /// One `<name>.avd` folder plus `<name>.ini` file per emulator.
    public var androidAVDs: URL { h(".android/avd") }
    public var androidSystemImages: URL { h("Library/Android/sdk/system-images") }
    /// SwiftUI preview simulators, documentation cache, simulator caches: Xcode recreates them.
    public var xcodeExtras: [(label: String, url: URL)] {
        [("SwiftUI previews", h("Library/Developer/XCPGDevices")),
         ("SwiftUI previews", h("Library/Developer/Xcode/UserData/Previews/Simulator Devices")),
         ("Documentation cache", h("Library/Developer/Xcode/DocumentationCache")),
         ("Simulator caches", h("Library/Developer/CoreSimulator/Caches"))]
    }
    public var editorExtensions: [(editor: String, bundleID: String, url: URL)] {
        [("VS Code", "com.microsoft.VSCode", h(".vscode/extensions")),
         ("Cursor", "com.todesktop.230313mzl4w4u92", h(".cursor/extensions"))]
    }
    public var packageCaches: [(tool: String, url: URL, kind: CleanKind)] {
        [("npm", h(".npm"), .rebuilds), ("Yarn", h("Library/Caches/Yarn"), .rebuilds),
         ("pnpm", h("Library/pnpm/store"), .rebuilds), ("pip", h("Library/Caches/pip"), .rebuilds),
         ("Homebrew", h("Library/Caches/Homebrew"), .rebuilds), ("CocoaPods", h("Library/Caches/CocoaPods"), .rebuilds),
         ("Gradle", h(".gradle/caches"), .rebuilds), ("Cargo", h(".cargo/registry"), .rebuilds),
         ("Cargo git", h(".cargo/git"), .rebuilds), ("Go modules", h("go/pkg/mod"), .rebuilds),
         ("Maven", h(".m2/repository"), .redownload), ("Bun", h(".bun/install/cache"), .rebuilds),
         ("uv", h(".cache/uv"), .rebuilds), ("pip", h(".cache/pip"), .rebuilds),
         ("Dart/Flutter", h(".pub-cache"), .redownload), ("Gradle wrapper", h(".gradle/wrapper/dists"), .rebuilds),
         // Not .rebuilds: projects' `.build/checkouts` link into it and stay broken until packages are installed again.
         ("swifterpm", h(".cache/swifterpm"), .redownload)]
    }
}
