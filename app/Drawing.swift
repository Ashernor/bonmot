// Shapes shared by the menu bar icon (app/main.swift) and the app icon (tools/make-icon.swift).
import AppKit

/// Nib shape centred on `c`, tip pointing down; slit and breather hole are cut out.
func drawNib(_ c: NSPoint, _ h: CGFloat, color: NSColor, cutColor: NSColor?) {
    let w = h * 0.62
    let p = NSBezierPath()
    p.move(to: NSPoint(x: c.x, y: c.y - h / 2))
    p.curve(to: NSPoint(x: c.x - w / 2, y: c.y + h * 0.12),
            controlPoint1: NSPoint(x: c.x - w * 0.2, y: c.y - h * 0.25), controlPoint2: NSPoint(x: c.x - w / 2, y: c.y - h * 0.05))
    p.line(to: NSPoint(x: c.x - w * 0.34, y: c.y + h / 2))
    p.line(to: NSPoint(x: c.x + w * 0.34, y: c.y + h / 2))
    p.line(to: NSPoint(x: c.x + w / 2, y: c.y + h * 0.12))
    p.curve(to: NSPoint(x: c.x, y: c.y - h / 2),
            controlPoint1: NSPoint(x: c.x + w / 2, y: c.y - h * 0.05), controlPoint2: NSPoint(x: c.x + w * 0.2, y: c.y - h * 0.25))
    color.setFill(); p.fill()
    if let cutColor { cutColor.set() } else { NSGraphicsContext.current?.compositingOperation = .destinationOut }
    let slit = NSBezierPath()
    slit.move(to: NSPoint(x: c.x, y: c.y - h * 0.42)); slit.line(to: NSPoint(x: c.x, y: c.y + h * 0.05))
    slit.lineWidth = h * 0.05; slit.stroke()
    NSBezierPath(ovalIn: NSRect(x: c.x - h * 0.07, y: c.y + h * 0.02, width: h * 0.14, height: h * 0.14)).fill()
    NSGraphicsContext.current?.compositingOperation = .sourceOver
}

/// Four-pointed spark.
func drawSpark(_ c: NSPoint, _ r: CGFloat, color: NSColor) {
    let p = NSBezierPath()
    for i in 0..<8 {
        let a = CGFloat(i) * .pi / 4, rr = i % 2 == 0 ? r : r * 0.32
        let pt = NSPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr)
        i == 0 ? p.move(to: pt) : p.line(to: pt)
    }
    p.close(); color.setFill(); p.fill()
}
