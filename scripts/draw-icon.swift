import AppKit

// Canonical vector artwork. Coordinates use a 1024-point canvas, bottom-left origin.
func drawIcon(size: Int, to url: URL) throws {
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
        let context = NSGraphicsContext(bitmapImageRep: bitmap) else { fatalError("Cannot create icon canvas") }
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = context
    let cg = context.cgContext
    cg.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    cg.setAllowsAntialiasing(true)

    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 184, yRadius: 184)
    cg.saveGState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.shadowBlurRadius = 28
    shadow.shadowOffset = NSSize(width: 0, height: -16)
    shadow.set()
    NSColor(calibratedRed: 0.02, green: 0.20, blue: 0.23, alpha: 1).setFill()
    tile.fill()
    cg.restoreGState()

    NSGradient(colors: [
        NSColor(calibratedRed: 0.015, green: 0.14, blue: 0.19, alpha: 1),
        NSColor(calibratedRed: 0.02, green: 0.42, blue: 0.39, alpha: 1)
    ])!.draw(in: tile, angle: 55)

    // Inset rim catches light without relying on fine detail at small sizes.
    NSColor.white.withAlphaComponent(0.14).setStroke()
    let rim = NSBezierPath(roundedRect: NSRect(x: 103, y: 103, width: 818, height: 818), xRadius: 181, yRadius: 181)
    rim.lineWidth = 3
    rim.stroke()

    let ribbon = CGMutablePath()
    ribbon.move(to: CGPoint(x: 512, y: 512))
    ribbon.addCurve(to: CGPoint(x: 272, y: 650), control1: CGPoint(x: 414, y: 650), control2: CGPoint(x: 342, y: 696))
    ribbon.addCurve(to: CGPoint(x: 272, y: 374), control1: CGPoint(x: 178, y: 588), control2: CGPoint(x: 178, y: 436))
    ribbon.addCurve(to: CGPoint(x: 512, y: 512), control1: CGPoint(x: 342, y: 328), control2: CGPoint(x: 414, y: 374))
    ribbon.addCurve(to: CGPoint(x: 752, y: 650), control1: CGPoint(x: 610, y: 650), control2: CGPoint(x: 682, y: 696))
    ribbon.addCurve(to: CGPoint(x: 752, y: 374), control1: CGPoint(x: 846, y: 588), control2: CGPoint(x: 846, y: 436))
    ribbon.addCurve(to: CGPoint(x: 512, y: 512), control1: CGPoint(x: 682, y: 328), control2: CGPoint(x: 610, y: 374))
    cg.saveGState()
    cg.addPath(ribbon)
    cg.setLineWidth(76)
    cg.setLineCap(.round)
    cg.setLineJoin(.round)
    cg.replacePathWithStrokedPath()
    cg.clip()
    let colors = [NSColor(calibratedRed: 0.16, green: 0.91, blue: 0.73, alpha: 1).cgColor,
                  NSColor(calibratedRed: 0.87, green: 1, blue: 0.95, alpha: 1).cgColor]
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1])!
    cg.drawLinearGradient(gradient, start: CGPoint(x: 250, y: 350), end: CGPoint(x: 740, y: 700), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    cg.restoreGState()
    guard let data = bitmap.representation(using: .png, properties: [:]) else { fatalError("Cannot encode icon") }
    try data.write(to: url)
}

let arguments = CommandLine.arguments
if arguments.count != 3 { fatalError("Usage: swift scripts/draw-icon.swift SIZE OUTPUT.png") }
guard let size = Int(arguments[1]), size > 0, size <= 1024 else { fatalError("Size must be 1…1024") }
try drawIcon(size: size, to: URL(fileURLWithPath: arguments[2]))
