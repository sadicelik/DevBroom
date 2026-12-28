import AppKit
import Testing
@testable import DevBroom

@MainActor @Test func windowShrinksToItsContentAndKeepsItsTop() async throws {
    let window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 400, height: 665), styleMask: .borderless,
                          backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    let content = FitWindow.FitView(frame: NSRect(x: 0, y: 0, width: 400, height: 665))
    window.contentView?.addSubview(content)
    content.setFrameSize(NSSize(width: 400, height: 341))
    try await Task.sleep(for: .milliseconds(100))
    #expect(window.frame == NSRect(x: 100, y: 424, width: 400, height: 341))
}
