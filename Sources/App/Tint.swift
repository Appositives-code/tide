import AppKit
import ImageIO
import SwiftUI

/// The color of the wallpaper, for the lower part of the open notch. It reads the picture file itself, never the screen.
final class WallTint: ObservableObject {
    static let shared = WallTint()
    @Published private(set) var color: RGB?
    private let q = DispatchQueue(label: "app.cove.tint", qos: .userInitiated); private var seen = ""
    /// Looks again when the picture has changed. Cheap enough for every opening.
    func look(_ screen: NSScreen? = NSScreen.main) {
        guard !KeyTap.quiet, let s = screen, let u = NSWorkspace.shared.desktopImageURL(for: s), Self.open(u) else { return }; look(at: u)
    }
    func look(at u: URL) {
        let made = (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate?.timeIntervalSince1970 ?? 0, k = "\(u.path) \(made)"; guard k != seen else { return }; seen = k
        q.async { let c = Self.small(u).flatMap(Self.pick); DispatchQueue.main.async { [weak self] in guard let self, self.seen == k, self.color != c else { return }; withAnimation(.easeInOut(duration: 0.4)) { self.color = c } } }
    }
    /// For checks and pictures, without a wallpaper.
    func pose(_ c: RGB?) { seen = ""; color = c }
    /// Folders macOS asks about before an app may read them. A color isn't worth a question, so there the glass shows its own.
    static func open(_ u: URL) -> Bool {
        let home = NSHomeDirectory(), p = u.standardizedFileURL.path
        return u.isFileURL && !["/Desktop/", "/Documents/", "/Downloads/", "/Library/Mobile Documents/", "/Library/CloudStorage/"].contains { p.hasPrefix(home + $0) } && !p.hasPrefix("/Volumes/")
    }
    static func small(_ u: URL) -> CGImage? {
        guard let s = CGImageSourceCreateWithURL(u as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 64, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary)
    }
    /// The color that stands out in the upper part, where the notch hangs. Strong colors count for more than gray ones.
    static func pick(_ i: CGImage) -> RGB? {
        let w = i.width, h = i.height; guard w > 0, h > 0 else { return nil }; var b = [UInt8](repeating: 0, count: w * h * 4)
        guard let c = CGContext(data: &b, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h)); var sum = (0.0, 0.0, 0.0), all = 0.0
        for y in 0..<max(1, h * 6 / 10) { for x in 0..<w {
            let o = (y * w + x) * 4, r = Double(b[o]) / 255, g = Double(b[o + 1]) / 255, u = Double(b[o + 2]) / 255, top = max(r, g, u), k = 0.02 + (top - min(r, g, u)) * top
            sum.0 += r * k; sum.1 += g * k; sum.2 += u * k; all += k } }
        return tone(RGB(sum.0 / all, sum.1 / all, sum.2 / all))
    }
    /// A little stronger than the average, and never so bright that white words get lost on it.
    static func tone(_ c: RGB) -> RGB {
        let l = c.luminance; func f(_ v: Double) -> Double { min(1, max(0, l + (v - l) * 1.7)) }
        let s = RGB(f(c.r), f(c.g), f(c.b)), m = s.luminance
        return m > 0.34 ? s.mixed(with: .black, 1 - 0.34 / m) : m < 0.10 ? s.mixed(with: .white, 0.10 - m) : s
    }
}
extension NotchLook {
    /// Black at the top, where the camera is, melting through the wallpaper's own color into nothing. The lower end is bare glass, with the desktop showing through it.
    func melt(_ c: RGB?, bright: Double) -> Gradient {
        let d = min(1, max(0, depth)) - 0.5, t = (tinted ? c ?? RGB(hex: 0x1c1c1c) : RGB(hex: 0x0c0c0c)).mixed(with: .black, 0.45 * bright)
        let stops: [(Double, Double, Double)] = [(0, 0, 1), (0.20, 0.04, 0.96), (0.42, 0.42, 0.76), (0.64, 0.86, 0.42), (0.84, 1, 0.17), (1, 1, 0.05)]
        return Gradient(stops: stops.map { at, k, a in .init(color: RGB.black.mixed(with: t, k).color.opacity(min(1, max(0.03, a + (d * 0.8 + bright * 0.68) * at))), location: at) })
    }
}
