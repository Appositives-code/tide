import AppKit

/// Whether any moving part of the desktop can be seen. Anything that moves makes macOS draw the display again sixty times a second, so the wallpaper and what falls over it rest while windows hide all of it.
final class Sight {
    static let shared = Sight()
    private var timer: Timer?, started = false, soon: DispatchWorkItem?
    private(set) var hidden = false

    func start() {
        guard !KeyTap.quiet, !started else { return }; started = true; let w = NSWorkspace.shared.notificationCenter
        for n in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didHideApplicationNotification, NSWorkspace.didUnhideApplicationNotification] { w.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in self?.later() } }
        changed()
    }
    /// Looks only while something moves on the desktop.
    func changed() {
        guard started else { return }; let need = !Tools.shared.wall.id.isEmpty || Tools.shared.fall.kind != .none
        if need, timer == nil { let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.look() }; t.tolerance = 0.8; RunLoop.main.add(t, forMode: .common); timer = t; look() }
        if !need { timer?.invalidate(); timer = nil }
    }
    private func later() { guard timer != nil else { return }; soon?.cancel(); let k = DispatchWorkItem { [weak self] in self?.look() }; soon = k; DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: k) }
    private func look() {
        let l = Self.solid(CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? [], front: NSWorkspace.shared.frontmostApplication?.processIdentifier)
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        let share = NSScreen.screens.map { s in let r = LiveWall.room(s); return Self.bare(CGRect(x: s.frame.minX + r.minX, y: top - s.frame.minY - r.maxY, width: r.width, height: r.height), l) }.max() ?? 1
        let h = Self.hides(was: hidden, share); guard h != hidden else { return }; hidden = h; LiveWall.shared.rest(h, "covered"); Skyfall.shared.rest(h, "covered")
    }

    /// Ordinary windows only. Everything above them may be see-through, like the sheet macOS lays over the display while windows are pushed aside to show the desktop. The app in front is the exception: when a game or a film fills the screen, its window is above the menu bar.
    static func solid(_ l: [[String: Any]], front: pid_t? = nil) -> [CGRect] { l.compactMap { w in
        guard let n = w[kCGWindowLayer as String] as? Int, n == 0 || n > 0 && front != nil && front != getpid() && w[kCGWindowOwnerPID as String] as? pid_t == front, (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.95, let b = w[kCGWindowBounds as String] as? NSDictionary else { return nil }; return CGRect(dictionaryRepresentation: b)
    } }
    /// How much of an area no window covers, from 0 to 1.
    static func bare(_ d: CGRect, _ windows: [CGRect]) -> Double {
        let l = windows.filter { $0.intersects(d) }, x = 48, y = 30; guard !l.isEmpty, d.width > 0 else { return 1 }; var free = 0
        for i in 0..<x { for j in 0..<y { let p = CGPoint(x: d.minX + (CGFloat(i) + 0.5) / CGFloat(x) * d.width, y: d.minY + (CGFloat(j) + 0.5) / CGFloat(y) * d.height); if !l.contains(where: { $0.contains(p) }) { free += 1 } } }
        return Double(free) / Double(x * y)
    }
    /// Only when nothing that moves is left to see. Two borders, so it doesn't flicker between them.
    static func hides(was: Bool, _ share: Double) -> Bool { share < (was ? 0.02 : 0.005) }
}
