#!/bin/bash
# Draws Resources/AppIcon.icns from the menu bar broom. Run it only after changing the drawing.
set -euo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/main.swift" <<'SWIFT'
import AppKit

/// Everything is drawn on a 1024-point canvas, flipped, then scaled to `pixels`.
func png(_ pixels: Int, _ body: () -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let cg = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
    let s = CGFloat(pixels) / 1024
    cg.translateBy(x: 0, y: CGFloat(pixels))
    cg.scaleBy(x: s, y: -s)
    body()
    return rep
}

func icon(_ pixels: Int) -> NSBitmapImageRep {
    png(pixels) {
        let cg = NSGraphicsContext.current!.cgContext
        let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
        NSGradient(starting: NSColor(srgbRed: 0.25, green: 0.52, blue: 0.98, alpha: 1),
                   ending: NSColor(srgbRed: 0.10, green: 0.20, blue: 0.62, alpha: 1))!.draw(in: tile, angle: 90)
        // Dust in the panel's group colours, in front of the bristles.
        for (x, y, r, c) in [(300, 790, 34, NSColor.systemYellow), (222, 700, 24, .systemGreen), (405, 835, 22, .systemPurple)] as [(CGFloat, CGFloat, CGFloat, NSColor)] {
            c.setFill()
            NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)).fill()
        }
        // A layer of its own, because the bristle gaps are cut out with `.clear`.
        cg.setShadow(offset: CGSize(width: 0, height: -10 * CGFloat(pixels) / 1024), blur: 24 * CGFloat(pixels) / 1024,
                     color: NSColor.black.withAlphaComponent(0.35).cgColor)
        cg.beginTransparencyLayer(auxiliaryInfo: nil)
        cg.translateBy(x: 235, y: 215)
        cg.scaleBy(x: 32, y: 32)
        BroomIcon.draw(.white)
        cg.endTransparencyLayer()
    }
}

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try icon(points * scale).representation(using: .png, properties: [:])!.write(to: dir.appending(path: name))
    }
}
SWIFT
mkdir "$TMP/AppIcon.iconset"
swiftc -o "$TMP/make" "$TMP/main.swift" Sources/DevBroom/BroomIcon.swift
"$TMP/make" "$TMP/AppIcon.iconset"
iconutil -c icns -o Resources/AppIcon.icns "$TMP/AppIcon.iconset"
echo "Drew Resources/AppIcon.icns"
