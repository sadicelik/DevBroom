import AppKit
import SwiftUI

/// Use as the panel's background. SwiftUI grows a MenuBarExtra window with its content but never shrinks it,
/// which leaves a see-through area around a panel that got shorter. This shrinks the window, keeping its top in place.
struct FitWindow: NSViewRepresentable {
    func makeNSView(context: Context) -> FitView { FitView() }
    func updateNSView(_ view: FitView, context: Context) {}

    final class FitView: NSView {
        override func setFrameSize(_ size: NSSize) {
            super.setFrameSize(size)
            fit()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            fit()
        }

        private func fit() {
            // Next turn: SwiftUI is still laying out here, and may be about to grow the window itself.
            DispatchQueue.main.async { [weak self] in
                guard let self, let window = self.window, self.bounds.height > 0,
                      window.frame.height > self.bounds.height else { return }
                var frame = window.frame
                frame.origin.y = frame.maxY - self.bounds.height
                frame.size.height = self.bounds.height
                window.setFrame(frame, display: true)
            }
        }
    }
}
