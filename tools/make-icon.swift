// Draws Bonmot's app icon (cream fountain-pen nib with a gold spark on a teal tile)
// and writes an .iconset folder: swiftc tools/make-icon.swift app/Drawing.swift (build.sh runs it together with app/Drawing.swift)
import AppKit

func drawIcon(_ s: CGFloat) {
    // macOS-style tile: inset rounded square with a soft gradient and shadow
    let tile = NSBezierPath(roundedRect: NSRect(x: s * 0.1, y: s * 0.1, width: s * 0.8, height: s * 0.8),
                            xRadius: s * 0.18, yRadius: s * 0.18)
    NSGraphicsContext.current?.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
    shadow.shadowOffset = NSSize(width: 0, height: -s * 0.01)
    shadow.shadowBlurRadius = s * 0.025
    shadow.set()
    NSGradient(colors: [NSColor(calibratedRed: 0.16, green: 0.62, blue: 0.55, alpha: 1),
                        NSColor(calibratedRed: 0.08, green: 0.40, blue: 0.38, alpha: 1)])!.draw(in: tile, angle: -90)
    NSGraphicsContext.current?.restoreGraphicsState()

    // nib, tilted like a pen in hand
    NSGraphicsContext.current?.saveGraphicsState()
    let t = NSAffineTransform(); t.translateX(by: s * 0.47, yBy: s * 0.47); t.rotate(byDegrees: -35); t.concat()
    drawNib(NSPoint(x: 0, y: 0), s * 0.48, color: NSColor(calibratedRed: 0.99, green: 0.96, blue: 0.88, alpha: 1),
            cutColor: NSColor(calibratedRed: 0.10, green: 0.45, blue: 0.40, alpha: 1))
    NSGraphicsContext.current?.restoreGraphicsState()
    drawSpark(NSPoint(x: s * 0.70, y: s * 0.30), s * 0.08, color: NSColor(calibratedRed: 1, green: 0.84, blue: 0.35, alpha: 1))
}

func png(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    drawIcon(CGFloat(px))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for pt in [16, 32, 128, 256, 512] {
    try! png(pt).write(to: URL(fileURLWithPath: "\(out)/icon_\(pt)x\(pt).png"))
    try! png(pt * 2).write(to: URL(fileURLWithPath: "\(out)/icon_\(pt)x\(pt)@2x.png"))
}
if CommandLine.arguments.count > 2 {
    try! png(512).write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
}
