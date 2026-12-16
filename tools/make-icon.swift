// Draws Bonmot's app icon (white robot with a speech bubble on a gradient tile)
// and writes an .iconset folder: swift tools/make-icon.swift <out.iconset> [preview.png]
import AppKit

func drawIcon(_ s: CGFloat) {
    // macOS-style tile: inset rounded square with a soft gradient
    let tile = NSRect(x: s * 0.1, y: s * 0.1, width: s * 0.8, height: s * 0.8)
    let path = NSBezierPath(roundedRect: tile, xRadius: s * 0.18, yRadius: s * 0.18)
    NSGraphicsContext.current?.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
    shadow.shadowOffset = NSSize(width: 0, height: -s * 0.01)
    shadow.shadowBlurRadius = s * 0.025
    shadow.set()
    NSGradient(colors: [NSColor(calibratedRed: 0.36, green: 0.33, blue: 0.95, alpha: 1),
                        NSColor(calibratedRed: 0.62, green: 0.30, blue: 0.93, alpha: 1)])!
        .draw(in: path, angle: -60)
    NSGraphicsContext.current?.restoreGraphicsState()

    // robot glyph, same geometry as the menu bar icon (22×18 grid), scaled into the tile
    let u = s * 0.8 / 26, ox = s * 0.1 + 2 * u, oy = s * 0.1 + 4.5 * u
    func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
        NSRect(x: ox + x * u, y: oy + y * u, width: w * u, height: h * u)
    }
    func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: ox + x * u, y: oy + y * u) }
    NSColor.white.set()
    let stem = NSBezierPath(); stem.move(to: p(7.5, 12)); stem.line(to: p(7.5, 15))
    stem.lineWidth = 1.4 * u; stem.stroke()
    NSBezierPath(ovalIn: r(6.1, 14.6, 2.8, 2.8)).fill()
    let head = NSBezierPath(roundedRect: r(1.5, 2.5, 12, 9.5), xRadius: 3 * u, yRadius: 3 * u)
    head.append(NSBezierPath(ovalIn: r(4.2, 6.6, 2.4, 2.6)))
    head.append(NSBezierPath(ovalIn: r(8.4, 6.6, 2.4, 2.6)))
    head.append(NSBezierPath(roundedRect: r(5.2, 4.2, 4.6, 1.2), xRadius: 0.6 * u, yRadius: 0.6 * u))
    head.windingRule = .evenOdd
    head.fill()
    NSBezierPath(roundedRect: r(0, 5.5, 1.6, 3.5), xRadius: 0.8 * u, yRadius: 0.8 * u).fill()
    NSBezierPath(roundedRect: r(13.4, 5.5, 1.6, 3.5), xRadius: 0.8 * u, yRadius: 0.8 * u).fill()
    let bubble = NSBezierPath(roundedRect: r(15.2, 10.2, 6.3, 5.6), xRadius: 2 * u, yRadius: 2 * u)
    bubble.lineWidth = 1.2 * u; bubble.stroke()
    let tail = NSBezierPath(); tail.move(to: p(16.4, 10.6)); tail.line(to: p(15.2, 8.6)); tail.line(to: p(18.0, 10.4))
    tail.lineWidth = 1.2 * u; tail.lineJoinStyle = .round; tail.stroke()
    NSBezierPath(rect: r(16.9, 13.4, 3.0, 0.9)).fill()
    NSBezierPath(rect: r(16.9, 11.7, 2.0, 0.9)).fill()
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
