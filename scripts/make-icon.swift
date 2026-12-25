// Draws the app icon: a white tick on a black square. Usage: swift make-icon.swift <iconset folder>
import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = points * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let s = CGFloat(px) / 1024
        NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s), xRadius: 185 * s, yRadius: 185 * s).fill()
        let tick = NSBezierPath()
        tick.move(to: NSPoint(x: 300 * s, y: 520 * s))
        tick.line(to: NSPoint(x: 455 * s, y: 365 * s))
        tick.line(to: NSPoint(x: 730 * s, y: 665 * s))
        tick.lineWidth = 120 * s
        NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1).setStroke()
        tick.stroke()
        try rep.representation(using: .png, properties: [:])!
            .write(to: folder.appendingPathComponent("icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"))
    }
}
