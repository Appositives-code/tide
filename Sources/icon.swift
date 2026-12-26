import AppKit
// Draws Onset's icon: the ring behind a mountain in first light. The same drawing as the logo's SVG.
let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
func draw(_ px: Int) -> Data {
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
    let g = NSGraphicsContext.current!.cgContext, k = CGFloat(px) / 1024
    g.scaleBy(x: k, y: k)
    func c(_ hex: Int, _ a: CGFloat = 1) -> NSColor { NSColor(deviceRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a) }
    // The drawing uses a 100-unit tile, measured from its top left corner like the SVG.
    g.translateBy(x: 100, y: 924); g.scaleBy(x: 8.24, y: -8.24)
    let tile = NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: 100, height: 100), xRadius: 23, yRadius: 23)
    g.saveGState(); tile.addClip()
    func fill(_ p: CGPath, _ l: [(Int, CGFloat)], _ a: CGPoint, _ b: CGPoint) {
        g.saveGState(); g.addPath(p); g.clip()
        g.drawLinearGradient(CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: l.map { c($0.0).cgColor } as CFArray, locations: l.map(\.1))!, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]); g.restoreGState()
    }
    func shape(_ p: [(CGFloat, CGFloat)]) -> CGPath { let q = CGMutablePath(); q.addLines(between: p.map { CGPoint(x: $0.0, y: $0.1) }); q.closeSubpath(); return q }
    fill(CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 100), transform: nil), [(0x4f9fb0, 0), (0xa6dbe0, 0.62), (0xf3d3bd, 0.8)], .zero, CGPoint(x: 0, y: 100))
    g.setStrokeColor(c(0xffffff).cgColor); g.setLineWidth(12); g.strokeEllipse(in: CGRect(x: 23.5, y: 16, width: 53, height: 53))
    g.saveGState(); g.translateBy(x: 0, y: 5)
    fill(shape([(-2, 92), (14, 80), (24, 72), (31, 62), (38, 58), (43, 47), (47, 45), (50, 36), (59, 35), (62, 46), (64, 100), (-2, 100)]), [(0xffb27c, 0), (0xee6a37, 0.5), (0xb8371a, 1)], CGPoint(x: 44.2, y: 35), CGPoint(x: 17.8, y: 100))
    fill(shape([(59, 35), (62, 47), (68, 52), (74, 65), (84, 73), (102, 86), (102, 102), (50, 102), (56, 74), (53, 60), (57, 48)]), [(0x5d3a35, 0), (0x1b2124, 1)], CGPoint(x: 0, y: 35), CGPoint(x: 0, y: 102))
    g.restoreGState()
    let hill = CGMutablePath(); hill.move(to: CGPoint(x: -2, y: 90)); hill.addCurve(to: CGPoint(x: 50, y: 82), control1: CGPoint(x: 18, y: 82), control2: CGPoint(x: 34, y: 80)); hill.addCurve(to: CGPoint(x: 102, y: 91), control1: CGPoint(x: 66, y: 84), control2: CGPoint(x: 84, y: 92)); hill.addLine(to: CGPoint(x: 102, y: 102)); hill.addLine(to: CGPoint(x: -2, y: 102)); hill.closeSubpath()
    fill(hill, [(0xd9481f, 0), (0x8d2a16, 0.55), (0x15191b, 1)], CGPoint(x: -2, y: 81), CGPoint(x: 102, y: 91))
    g.restoreGState()
    g.saveGState(); g.addPath(CGPath(roundedRect: CGRect(x: 0.5, y: 0.5, width: 99, height: 99), cornerWidth: 22.5, cornerHeight: 22.5, transform: nil)); g.setLineWidth(1); g.replacePathWithStrokedPath(); g.clip()
    g.drawLinearGradient(CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [c(0xffffff, 0.6).cgColor, c(0xffffff, 0.08).cgColor, c(0xffffff, 0.16).cgColor] as CFArray, locations: [0, 0.5, 1])!, start: .zero, end: CGPoint(x: 0, y: 100), options: []); g.restoreGState()
    NSGraphicsContext.restoreGraphicsState(); return r.representation(using: .png, properties: [:])!
}
for s in [16, 32, 128, 256, 512] { try! draw(s).write(to: URL(fileURLWithPath: "\(out)/icon_\(s)x\(s).png")); try! draw(s * 2).write(to: URL(fileURLWithPath: "\(out)/icon_\(s)x\(s)@2x.png")) }
