import AppKit
import AVFoundation
import CryptoKit
import SwiftUI
import Vision
import WebKit

/// The tools that needed a way around: one display off, moving covers and the keychain helper.
/// Nothing here touches a real display, your keychain items, this Mac's sound or anything outside it.
extension SelfTest {
    static func beyond(_ base: URL) { let b = base.appendingPathComponent("beyond"); try! FileManager.default.createDirectory(at: b, withIntermediateDirectories: true); screens(); covers(); keeper() }
    private static func until(_ s: Double = 6, _ ok: () -> Bool) { let end = Date() + s; while !ok(), Date() < end { Snapshots.pump(0.05) } }

    private static func screens() {
        let a = ScreenRule.Seen(id: 1, lit: true), b = ScreenRule.Seen(id: 2, lit: true), dark = ScreenRule.Seen(id: 2, lit: false)
        check("the last lit display can't be switched off", ScreenRule.may(1, [a, b]) && !ScreenRule.may(1, [a]) && !ScreenRule.may(1, [a, dark]) && !ScreenRule.may(2, [a, dark]) && !ScreenRule.may(9, [a, b]))
        check("displays come back when none is lit", ScreenRule.stranded([dark]) && ScreenRule.stranded([]) && !ScreenRule.stranded([a, dark]))
        check("the guard only knows its own three jobs", Sentry.read("screen:5") == .screen(5) && Sentry.read("light:5:0.6") == .light(5, 0.6) && Sentry.read("light:5:9") == .light(5, 1) && Sentry.read("lock") == .lock && ["", "screen", "screen:x", "light:5", "lock:1", "rm:/", "screen:-1", "light:5:0.6:7"].allSatisfy { Sentry.read($0) == nil })
        // A job it doesn't know, so it does nothing here but wait and leave.
        let s = Sentry(["nothing"]); Snapshots.pump(0.4); let was = s?.alive == true; s?.dismiss(); until(3) { s?.alive == false }; check("the guard waits, and leaves when all is well", was && s?.alive == false)
        let p = Process(), way = Pipe(); p.executableURL = Bundle.main.executableURL; p.arguments = ["--sentry"]; p.standardInput = way; try? p.run(); Snapshots.pump(0.4); let on = p.isRunning; try? way.fileHandleForWriting.close(); until(3) { !p.isRunning }; check("the guard notices when Onset is gone", on && !p.isRunning)
        let q = Process(); q.executableURL = Bundle.main.executableURL; q.arguments = ["--display", "on", "nothing"]; try? q.run(); until(3) { !q.isRunning }; check("the display helper leaves when it isn't told which display", !q.isRunning && q.terminationStatus == 2); if q.isRunning { q.terminate() }
        ScreenSwitch.shared.turnOff(CGMainDisplayID(), name: "Main"); check("checks never switch a real display off", ScreenSwitch.shared.off.isEmpty)
    }

    /// Only a copy signed with Onset's certificate is let in. A test copy without it has to be turned away.
    private static func keeper() {
        let probe = Data("probe".utf8), wrote = Secrets.write(probe, "selftest"), back = Secrets.read("selftest"); if wrote { Secrets.write(nil, "selftest") }
        check("the key keeper lets in Onset and nobody else", wrote ? back == probe && Secrets.read("selftest") == nil : back == nil, wrote ? "let in" : "turned away")
    }

    private static func covers() {
        func search(_ l: [[String: Any]]) -> Data { try! JSONSerialization.data(withJSONObject: ["results": l]) }
        let all = search([["artistName": "Someone Else", "collectionName": "First Light", "collectionViewUrl": "https://music.apple.com/us/album/a/1?uo=4"], ["artistName": "Sample Artist", "collectionName": "First Light (Deluxe)", "collectionViewUrl": "https://music.apple.com/us/album/b/2?uo=4"], ["artistName": "Sample Artist", "collectionName": "First Light", "collectionViewUrl": "https://music.apple.com/us/album/c/3?uo=4"]])
        check("finds the right album", MovingCovers.pick(all, artist: "Sample Artist", album: "First Light")?.absoluteString == "https://music.apple.com/us/album/c/3" && MovingCovers.pick(all, artist: "Sample Artist", album: "First Light (Deluxe)")?.path == "/us/album/b/2" && MovingCovers.pick(all, artist: "Nobody", album: "First Light") == nil && MovingCovers.pick(all, artist: "Sample Artist", album: "Other") == nil && MovingCovers.pick(Data("x".utf8), artist: "a", album: "b") == nil)
        check("an album page anywhere else is ignored", MovingCovers.pick(search([["artistName": "A", "collectionName": "B", "collectionViewUrl": "https://example.com/a"]]), artist: "A", album: "B") == nil)
        check("only Apple's own video server counts", MovingCovers.video(#"<x src="https://mvod.itunes.apple.com/itunes-assets/HLS/v4/1f/P5_default.m3u8" y>"#)?.path == "/itunes-assets/HLS/v4/1f/P5_default.m3u8" && MovingCovers.video("https://mvod.itunes.apple.com.example.com/a.m3u8") == nil && MovingCovers.video("https://example.com/mvod.itunes.apple.com/a.m3u8") == nil && MovingCovers.video("") == nil)
        let z = CGSize(width: 100, height: 100), p = LiveCover.Pane.path(z, 1, deep: false), q = LiveCover.Pane.path(z, 1, deep: true)
        // Wherever it drifts, the picture still covers its frame, and it ends where it began.
        let full = (p + q).allSatisfy { m in let half = 50 * m.m11; return half - abs(m.m41) >= 49.99 && half - abs(m.m42) >= 49.99 }; check("a drifting cover never shows an edge, and has no jump", full && CATransform3DEqualToTransform(p[0], p[4]) && CATransform3DEqualToTransform(q[0], q[4]))
        check("a speck or a full cover isn't split", MovingCovers.fits(0.3) && !MovingCovers.fits(0.01) && !MovingCovers.fits(0.9))
        let c = peak().cgImage(forProposedRect: nil, context: nil, hints: nil)!; if let l = MovingCovers.split(c), let f = l.front.cgImage(forProposedRect: nil, context: nil, hints: nil), let b = l.back.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            let fb = NSBitmapImageRep(cgImage: f), bb = NSBitmapImageRep(cgImage: b); var clear = 0, holes = 0, n = 0; for y in stride(from: 4, to: fb.pixelsHigh - 4, by: 9) { for x in stride(from: 4, to: fb.pixelsWide - 4, by: 9) { n += 1; if (fb.colorAt(x: x, y: y)?.alphaComponent ?? 1) < 0.1 { clear += 1 }; if (bb.colorAt(x: x, y: y)?.alphaComponent ?? 0) < 0.99 { holes += 1 } } }
            check("a cover is split into someone in front and a whole background", clear > n / 5 && clear < n && holes == 0 && f.width == c.width && b.width == c.width, "\(clear) of \(n) clear, \(holes) holes"); if let d = pictures { try? bb.representation(using: .png, properties: [:])?.write(to: d.appendingPathComponent("cover-back.png")); try? fb.representation(using: .png, properties: [:])?.write(to: d.appendingPathComponent("cover-front.png")) }
        } else { print("SKIP splitting a cover: this Mac's Vision found nothing in front") }
    }

}

/// `Onset --screen-check <way>` switches a pretend display off and back on. A real one is never touched, and without a pretend one it does nothing.
/// The ways: `back` turns it on again, `wait` lets the 15 seconds run out, and `die` ends Onset in the middle, so the guard has to do it. `replug` waits for the pretend display to go and come back.
enum ScreenCheck {
    /// The numbers a pretend display made for this check carries.
    static func pretend(_ d: CGDirectDisplayID) -> Bool { CGDisplayVendorNumber(d) == 0x3456 && CGDisplayModelNumber(d) == 0x1234 && CGDisplayIsBuiltin(d) == 0 }
    static var active: [CGDirectDisplayID] { var n: UInt32 = 0, l = [CGDirectDisplayID](repeating: 0, count: 16); CGGetActiveDisplayList(16, &l, &n); return Array(l.prefix(Int(n))) }
    static func run(_ way: String) -> Never {
        NSApp.setActivationPolicy(.accessory); let pump = Snapshots.pump, s = ScreenSwitch.shared; pump(0.3)
        guard let d = active.first(where: pretend) else { print("SKIP screen check: there is no pretend display"); exit(0) }; var bad = 0
        func ck(_ n: String, _ ok: Bool) { print(ok ? "PASS" : "FAIL", way, n); if !ok { bad += 1 } }
        for apart in way == "back" ? [true, false] : [true] {
            Tools.shared.energy.apart = apart; let n = active.count; let t0 = CACurrentMediaTime(); s.turnOff(d, name: "Pretend"); ck("Onset keeps running meanwhile", CACurrentMediaTime() - t0 < 0.5); pump(0.8); for _ in 0..<50 where apart && active.count == n { pump(0.2) }; pump(0.4)
            ck(apart ? "a display is really disconnected" : "a display goes black", apart ? active.count == n - 1 && s.off.first?.apart == true : active.count == n && NSApp.windows.contains { $0.isVisible && $0.backgroundColor == .black }); ck("it asks whether to keep it off", s.asking != nil && NSApp.windows.contains { $0.isVisible && $0.frame.width == 356 })
            if way == "die" { print("PASS die ended Onset on purpose"); fflush(stdout); kill(getpid(), SIGKILL) }
            if way == "replug" {
                func here() -> CGDirectDisplayID? { var n: UInt32 = 0, l = [CGDirectDisplayID](repeating: 0, count: 16); CGGetOnlineDisplayList(16, &l, &n); return l.prefix(Int(n)).first(where: pretend) }
                func wait(_ t: Double, _ ok: () -> Bool) -> Bool { let end = Date() + t; while !ok(), Date() < end { pump(0.2) }; return ok() }
                s.keep(); print("INFO unplug it now"); fflush(stdout); ck("it can be unplugged while it is off", wait(20) { here() == nil }); s.all(); ck("Onset notes that it is still owed", UserDefaults.standard.stringArray(forKey: "screens.owed")?.count == 1); print("INFO plug it in now"); fflush(stdout)
                ck("it comes back lit when it is plugged in again", wait(20) { here().map { CGDisplayIsActive($0) != 0 } == true }); let t1 = Date(), gone = wait(8) { UserDefaults.standard.stringArray(forKey: "screens.owed") == nil }; print("INFO note after", String(format: "%.1f s", Date().timeIntervalSince(t1)), "display there", here() != nil, "noted", UserDefaults.standard.stringArray(forKey: "screens.owed") ?? [], "is", here().flatMap { CGDisplayCreateUUIDFromDisplayID($0) }.map { CFUUIDCreateString(nil, $0.takeRetainedValue()) as String } ?? "gone"); ck("and the note is gone", gone); exit(bad == 0 ? 0 : 1)
            }
            if way == "wait" { for _ in 0..<130 where active.count != n || !s.off.isEmpty { pump(0.2) } } else { s.keep(); pump(0.4); ck("it stays off once you say so", s.asking == nil && s.off.count == 1); s.all(); pump(1); for _ in 0..<50 where active.count != n { pump(0.2) } }
            ck("the display comes back", active.count == n && s.off.isEmpty)
        }
        exit(bad == 0 ? 0 : 1)
    }
}

extension Snapshots {
    /// Moving covers and switching a display off.
    static func beyond(_ dir: URL) {
        func pic<V: View>(_ v: V, _ w: CGFloat, _ h: CGFloat, _ n: String, dark: Bool = true, wait: Double = 0.5) { shot(v, wait: wait, CGSize(width: w, height: h), dir.appendingPathComponent(n + ".png"), dark: dark) }
        let page = Color(nsColor: .windowBackgroundColor), wall = LinearGradient(colors: [Color(white: 0.3), Color(white: 0.6)], startPoint: .topLeading, endPoint: .bottomTrailing)
        ScreenSwitch.shared.pose([.init(id: 9, name: "Studio Display", apart: true, light: nil)], 11); pic(KeepOffCard().padding(20).background(wall), 396, 164, "z3-keep-off", wait: 0.8); pic(VStack(alignment: .leading) { ScreensOff() }.padding(20).background(page), 620, 170, "z3-off-row"); ScreenSwitch.shared.pose([], 0)
        pic(VStack(alignment: .leading, spacing: 12) { CoverOptions() }.padding(20).background(page), 620, 300, "z6-cover-options")
        let c = peak(); pic(LiveCover(image: c, front: nil).frame(width: 300, height: 300).clipShape(RoundedRectangle(cornerRadius: 16)), 320, 320, "z7-cover-early", wait: 0.4); pic(LiveCover(image: c, front: nil).frame(width: 300, height: 300).clipShape(RoundedRectangle(cornerRadius: 16)), 320, 320, "z7-cover-later", wait: 5)
    }
}
