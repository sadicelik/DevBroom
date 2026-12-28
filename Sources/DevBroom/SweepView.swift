import DevBroomCore
import SwiftUI

/// The finish of a clean: a broom sweeps specks in the cleaned groups' colours off the panel once, then stands still.
struct SweepView: View {
    let groups: [CategoryGroup]
    /// Off for the README screenshots, which need the same picture every time.
    var animated = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var finished = false

    private static let duration = 1.5

    var body: some View {
        let still = finished || reduceMotion || !animated
        TimelineView(.animation(paused: still)) { context in
            Canvas { canvas, size in
                let floor = size.height - 6
                if still {
                    drawBroom(canvas, at: CGPoint(x: size.width / 2, y: floor), tilt: .degrees(14))
                } else {
                    let t = min(max(context.date.timeIntervalSince(start) / Self.duration, 0), 1)
                    let x = t * (size.width + 80) - 40
                    drawSpecks(canvas, size: size, floor: floor, broomX: x)
                    drawBroom(canvas, at: CGPoint(x: x, y: floor), tilt: .degrees(-16 + 9 * sin(t * 26)))
                }
            }
        }
        .frame(height: 90)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
        .task {
            start = Date()
            try? await Task.sleep(for: .seconds(Self.duration))
            if !Task.isCancelled { finished = true }
        }
    }

    private func drawSpecks(_ canvas: GraphicsContext, size: CGSize, floor: CGFloat, broomX: CGFloat) {
        func scatter(_ v: Double) -> Double { abs(sin(v) * 43_758.5453).truncatingRemainder(dividingBy: 1) }  // looks random, same every frame
        for i in 0..<120 where !groups.isEmpty {
            let n = Double(i), a = scatter(n + 1), b = scatter(n + 200.5), radius = 1.2 + 1.8 * scatter(n + 400.25)
            var x = a * size.width, y = floor - b * b * 16
            let front = broomX + 18 + b * 30
            if x < front { x = front; y -= b * 12 }  // pushed along, a little in the air
            guard x < size.width else { continue }
            canvas.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)),
                        with: .color(groups[i % groups.count].color))
        }
    }

    /// The menu bar broom's parts (handle, band, bristles), standing on `foot`.
    private func drawBroom(_ canvas: GraphicsContext, at foot: CGPoint, tilt: Angle) {
        var c = canvas
        c.translateBy(x: foot.x, y: foot.y)
        c.rotate(by: tilt)
        var handle = Path()
        handle.move(to: CGPoint(x: 0, y: -30))
        handle.addLine(to: CGPoint(x: 0, y: -74))
        c.stroke(handle, with: .color(.primary), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        var bristles = Path()
        bristles.addLines([CGPoint(x: -10, y: -24), CGPoint(x: 10, y: -24), CGPoint(x: 15, y: 0), CGPoint(x: -15, y: 0)])
        bristles.closeSubpath()
        c.fill(bristles, with: .color(.yellow))
        c.fill(Path(roundedRect: CGRect(x: -11, y: -32, width: 22, height: 8), cornerRadius: 2.5), with: .color(.primary))
    }
}
