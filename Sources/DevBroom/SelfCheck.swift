import AppKit
import SwiftUI

/// `DevBroom --self-check`: opens the real menu bar panel with example data, opens and closes its parts with real clicks,
/// and exits with code 1 if the window does not follow its content. Run by `scripts/build-release.sh`.
@MainActor enum SelfCheck {
    static let isRequested = CommandLine.arguments.contains("--self-check")

    static func startIfRequested(_ model: AppModel) {
        guard isRequested else { return }
        Task {
            guard let button = await wait(for: { find(NSStatusBarButton.self) }) else { finish("no menu bar item appeared") }
            button.performClick(nil)
            guard let scroll = await wait(for: { find(NSScrollView.self) }), let panel = scroll.window else {
                finish("the panel did not open")
            }
            // The same content outside the panel says how tall the window should be.
            let content = NSHostingView(rootView: PopoverView(model: model))
            let reference = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
            reference.isReleasedWhenClosed = false
            reference.contentView = content
            await settle()
            let closed = content.fittingSize.height
            @MainActor func check(_ step: String, _ isRight: @MainActor (CGFloat) -> Bool) {
                let height = panel.frame.height
                print("\(step): window \(height), closed content \(closed)")
                if !isRight(height) { finish("wrong window height after: \(step)") }
            }
            check("open panel") { abs($0 - closed) < 1 }

            // Distances from the panel's top, which stays in place: the disk line sits just above the closed panel's list.
            let listTop = panel.frame.height - scroll.convert(scroll.bounds, to: nil).maxY
            for (name, y) in [("disk line", listTop - 17), ("first group", listTop + 22)] {
                await click(panel, fromTop: y)
                check("expand \(name)") { $0 > closed + 20 }
                await click(panel, fromTop: y)
                check("collapse \(name)") { abs($0 - closed) < 1 }
            }
            finish(nil)
        }
    }

    private static func click(_ window: NSWindow, fromTop y: CGFloat) async {
        guard window.isVisible else { finish("the panel closed during the check") }
        let point = NSPoint(x: 80, y: window.frame.height - y)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                           windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
            if let event { NSApp.postEvent(event, atStart: false) }
        }
        await settle()
    }

    /// Lets SwiftUI finish its layout passes.
    private static func settle() async { try? await Task.sleep(for: .milliseconds(700)) }

    private static func wait<T>(for value: () -> T?) async -> T? {
        for _ in 0..<50 {
            if let found = value() { return found }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return nil
    }

    private static func find<V: NSView>(_ type: V.Type) -> V? {
        func search(_ view: NSView) -> V? { view as? V ?? view.subviews.lazy.compactMap(search).first }
        return NSApp.windows.lazy.compactMap { $0.contentView.flatMap(search) }.first
    }

    private static func finish(_ problem: String?) -> Never {
        Screenshots.removeDemoSettings()
        print(problem.map { "Self-check FAILED: \($0)" } ?? "Self-check passed")
        exit(problem == nil ? 0 : 1)
    }
}
