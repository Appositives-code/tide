import AppKit
import ApplicationServices
import Carbon.HIToolbox
import ScreenCaptureKit
import SwiftUI

/// Reads and moves other apps' windows. Positions here have their origin at the top left of the main screen.
enum AX {
    static func value(_ e: AXUIElement, _ a: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil }
    static func string(_ e: AXUIElement, _ a: String) -> String? { value(e, a) as? String }
    static func bool(_ e: AXUIElement, _ a: String) -> Bool { value(e, a) as? Bool ?? false }
    static func element(_ e: AXUIElement, _ a: String) -> AXUIElement? { guard let v = value(e, a), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }; return (v as! AXUIElement) }
    static func elements(_ e: AXUIElement, _ a: String) -> [AXUIElement] { value(e, a) as? [AXUIElement] ?? [] }
    static func at(_ p: CGPoint) -> AXUIElement? { let s = AXUIElementCreateSystemWide(); AXUIElementSetMessagingTimeout(s, 0.15); var e: AXUIElement?; return AXUIElementCopyElementAtPosition(s, Float(p.x), Float(p.y), &e) == .success ? e : nil }
    static func window(at p: CGPoint) -> AXWin? {
        guard var e = at(p) else { return nil }
        if string(e, kAXRoleAttribute) != kAXWindowRole { guard let w = element(e, kAXWindowAttribute) else { return nil }; e = w }
        return AXWin(e)
    }
    static func focused() -> AXWin? {
        guard let a = NSWorkspace.shared.frontmostApplication, a.processIdentifier != getpid() else { return nil }
        let e = AXUIElementCreateApplication(a.processIdentifier); AXUIElementSetMessagingTimeout(e, 0.5)
        return (element(e, kAXFocusedWindowAttribute) ?? element(e, kAXMainWindowAttribute)).flatMap(AXWin.init)
    }
    static func windows(_ pid: pid_t) -> [AXWin] {
        let e = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(e, 0.3)
        return elements(e, kAXWindowsAttribute).compactMap(AXWin.init).filter { let s = string($0.element, kAXSubroleAttribute); return s == kAXStandardWindowSubrole || s == kAXDialogSubrole || $0.minimized }
    }
    /// Turns a screen rectangle measured from the bottom left into one measured from the top left. Works both ways.
    static func flip(_ r: CGRect) -> CGRect { let h = NSScreen.screens.first?.frame.maxY ?? 0; return CGRect(x: r.minX, y: h - r.maxY, width: r.width, height: r.height) }
}
struct AXWin {
    let element: AXUIElement, pid: pid_t
    init?(_ e: AXUIElement) { var p: pid_t = 0; guard AXUIElementGetPid(e, &p) == .success else { return nil }; element = e; pid = p }
    var id: CGWindowID { onset_window_id(element) }
    var title: String { AX.string(element, kAXTitleAttribute) ?? "" }
    var bundle: String { NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? "" }
    var minimized: Bool { get { AX.bool(element, kAXMinimizedAttribute) } nonmutating set { AXUIElementSetAttributeValue(element, kAXMinimizedAttribute as CFString, newValue as CFBoolean) } }
    var fullScreen: Bool { get { AX.bool(element, "AXFullScreen") } nonmutating set { AXUIElementSetAttributeValue(element, "AXFullScreen" as CFString, newValue as CFBoolean) } }
    var frame: CGRect? {
        var p = CGPoint.zero, s = CGSize.zero
        guard let a = AX.value(element, kAXPositionAttribute), let b = AX.value(element, kAXSizeAttribute), CFGetTypeID(a) == AXValueGetTypeID(), CFGetTypeID(b) == AXValueGetTypeID(), AXValueGetValue(a as! AXValue, .cgPoint, &p), AXValueGetValue(b as! AXValue, .cgSize, &s) else { return nil }
        return CGRect(origin: p, size: s)
    }
    func move(_ p: CGPoint) { var p = p; if let v = AXValueCreate(.cgPoint, &p) { AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, v) } }
    func size(_ s: CGSize) { var s = s; if let v = AXValueCreate(.cgSize, &s) { AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, v) } }
    /// Some apps slide their windows while an assistive feature is on, which makes them land in the wrong place, so it is paused.
    func set(_ r: CGRect) {
        let a = AXUIElementCreateApplication(pid), k = "AXEnhancedUserInterface" as CFString, was = AX.bool(a, "AXEnhancedUserInterface")
        if was { AXUIElementSetAttributeValue(a, k, kCFBooleanFalse) }
        size(r.size); move(r.origin); size(r.size)
        if was { AXUIElementSetAttributeValue(a, k, kCFBooleanTrue) }
    }
    func raise() { AXUIElementPerformAction(element, kAXRaiseAction as CFString) }
    func focus() { if minimized { minimized = false }; AXUIElementSetAttributeValue(element, kAXMainAttribute as CFString, kCFBooleanTrue); raise(); let a = NSRunningApplication(processIdentifier: pid); if a?.isHidden == true { a?.unhide() }; a?.activate() }
    func close() { if let b = AX.element(element, kAXCloseButtonAttribute) { AXUIElementPerformAction(b, kAXPressAction as CFString) } }
}

// MARK: Layouts

final class Layouts {
    static let shared = Layouts()
    private var before: [CGWindowID: CGRect] = [:], last: (id: CGWindowID, snap: Snap, frame: CGRect, times: Int)?
    static func screens() -> [(full: CGRect, usable: CGRect)] { NSScreen.screens.map { (AX.flip($0.frame), AX.flip($0.visibleFrame)) } }
    /// The screen holding most of a window.
    static func index(_ f: CGRect, _ s: [CGRect]) -> Int { s.indices.max { a, b in func area(_ i: Int) -> CGFloat { let x = s[i].intersection(f); return x.isNull ? 0 : x.width * x.height }; return area(a) < area(b) } ?? 0 }
    func apply(_ s: Snap, to window: AXWin? = nil, repeats: Bool = true) {
        guard AXIsProcessTrusted() else { KeyTap.ask(); return }
        let p = Tools.shared.windows; guard let w = window ?? AX.focused(), !p.skip.contains(w.bundle), let f = w.frame else { Chime.refuse(); return }
        if s == .fullScreen { w.fullScreen.toggle(); return }; if w.fullScreen { w.fullScreen = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { self.apply(s, to: w, repeats: repeats) }; return }
        let id = w.id, scr = Self.screens(), i = Self.index(f, scr.map(\.full)); guard scr.indices.contains(i) else { return }
        if s == .restore { if let b = before[id] { w.set(b); before[id] = nil; last = nil }; return }
        if s == .nextDisplay || s == .previousDisplay {
            guard scr.count > 1 else { return }
            let order = scr.indices.sorted { (scr[$0].full.minX, scr[$0].full.minY) < (scr[$1].full.minX, scr[$1].full.minY) }, n = order.firstIndex(of: i)! + (s == .nextDisplay ? 1 : -1), j = order[(n + order.count) % order.count]
            w.set(Snap.carry(f, from: scr[i].usable, to: scr[j].usable)); return
        }
        var times = 0; if repeats, p.cycle, let l = last, l.id == id, l.snap == s, near(l.frame, f) { times = l.times + 1 }
        guard let r = s.next(times).frame(in: scr[i].usable, window: f, gap: p.gap, edge: p.edge, almost: p.almost) else { return }
        if before[id] == nil || last?.id != id { before[id] = last?.id == id ? before[id] : before[id].flatMap { near(f, $0) ? nil : $0 } ?? f }
        w.set(r)
        // Windows with a smallest size may stick out of the screen, so pull them back in.
        if let n = w.frame, n.maxX > scr[i].usable.maxX + 1 || n.maxY > scr[i].usable.maxY + 1 { w.move(CGPoint(x: max(scr[i].usable.minX, min(n.minX, scr[i].usable.maxX - n.width)), y: max(scr[i].usable.minY, min(n.minY, scr[i].usable.maxY - n.height)))) }
        last = (id, s, w.frame ?? r, times); if before.count > 200 { before = before.filter { $0.key == id } }
    }
    private func near(_ a: CGRect, _ b: CGRect) -> Bool { abs(a.minX - b.minX) < 6 && abs(a.minY - b.minY) < 6 && abs(a.width - b.width) < 6 && abs(a.height - b.height) < 6 }
    /// The size a window had before it was arranged, for pulling it off an edge.
    func original(_ id: CGWindowID) -> CGRect? { before[id] }
    func forget(_ id: CGWindowID) { before[id] = nil; if last?.id == id { last = nil } }
}

// MARK: The Dock

// MARK: Open windows, for the command bar

struct WinItem: Identifiable {
    let win: AXWin?, app: NSRunningApplication, title: String, windowID: CGWindowID, minimized: Bool
    var id: String { windowID != 0 ? "w\(windowID)" : "a\(app.processIdentifier)-\(title)" }
    var icon: NSImage { app.icon ?? NSImage() }
    /// Every window, the most recently used first.
    static func all() -> [WinItem] {
        let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        var rank: [CGWindowID: Int] = [:], shown: Set<CGWindowID> = [], owners: [pid_t] = []
        for (i, w) in list.enumerated() where w[kCGWindowLayer as String] as? Int == 0 {
            guard let n = w[kCGWindowNumber as String] as? CGWindowID, let o = w[kCGWindowOwnerPID as String] as? pid_t else { continue }
            rank[n] = i; if w[kCGWindowIsOnscreen as String] as? Bool == true { shown.insert(n); if !owners.contains(o) { owners.append(o) } }
        }
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && !$0.isTerminated }
        var out: [(WinItem, Int)] = []
        for a in apps {
            let ws = AX.windows(a.processIdentifier).map { ($0, $0.id, $0.minimized) }
            for w in ws { let r = (rank[w.1] ?? 9999) + (shown.contains(w.1) ? 0 : 10_000) + (w.2 ? 100_000 : 0) - (a.processIdentifier == front && shown.contains(w.1) ? 5000 : 0); out.append((WinItem(win: w.0, app: a, title: w.0.title, windowID: w.1, minimized: w.2), r)) }
        }
        return out.sorted { $0.1 < $1.1 }.map(\.0)
    }
}

// MARK: Quit on close and Space order

enum SpaceOrder {
    static func set(_ on: Bool) {
        let d = UserDefaults.standard, dock = "com.apple.dock" as CFString, k = "mru-spaces" as CFString, now = CFPreferencesCopyAppValue(k, dock) as? Bool ?? true
        if on { guard now else { return }; d.set(true, forKey: "t.spacesBefore") } else { guard d.bool(forKey: "t.spacesBefore") else { return }; d.removeObject(forKey: "t.spacesBefore"); guard !now else { return } }
        CFPreferencesSetAppValue(k, !on as CFBoolean, dock); CFPreferencesAppSynchronize(dock)
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first?.terminate()
    }
}
