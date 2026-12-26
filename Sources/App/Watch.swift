import AppKit
import ScreenCaptureKit
import SwiftUI

// MARK: Menu bar readings

/// One menu bar item with the readings you choose.
final class Readings: NSObject {
    static let shared = Readings()
    private var item: NSStatusItem?, timer: Timer?
    func refresh() {
        guard Tools.shared.has(.readouts), !Tools.shared.monitor.items.isEmpty else { timer?.invalidate(); timer = nil; if let i = item { NSStatusBar.system.removeStatusItem(i) }; item = nil; return }
        if item == nil { let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength); i.autosaveName = "OnsetReadings"; i.button?.target = self; i.button?.action = #selector(open); item = i; timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.draw() }; timer?.tolerance = 0.5 }
        draw()
    }
    @objc private func open() { MainWindow.shared.show(.activity) }
    /// A value from 0 to 1 for the bars, and the words.
    static func value(_ i: MonitorPrefs.Item) -> (Double, String) {
        let s = Stats.shared, b = Battery.shared; func pc(_ v: Double) -> (Double, String) { (v, "\(Int((v * 100).rounded()))%") }
        func speed(_ v: Double) -> (Double, String) { (min(1, v / 12_500_000), v >= 1e6 ? String(format: "%.1f MB", v / 1e6) : "\(Int(v / 1000)) KB") }
        switch i {
        case .cpu: return pc(s.cpu); case .gpu: return pc(s.gpu ?? 0); case .memory: return pc(s.memPressure)
        case .heat: return s.cpuTemp.map { ($0 / 105, Prefs.shared.temp($0, digits: 0)) } ?? (0, "n/a"); case .gpuHeat: return s.gpuTemp.map { ($0 / 105, Prefs.shared.temp($0, digits: 0)) } ?? (0, "n/a")
        case .netDown: return speed(s.netIn); case .netUp: return speed(s.netOut); case .disk: return pc(s.diskTotal > 0 ? 1 - Double(s.diskFree) / Double(s.diskTotal) : 0)
        case .battery: return b.present ? (Double(b.percent) / 100, "\(b.percent)%") : (0, "n/a"); case .watts: return s.watts.map { ($0 / 100, String(format: "%.0f W", $0)) } ?? (0, "n/a"); case .fan: return s.fans.first.map { ($0.rpm / 6000, "\(Int($0.rpm))") } ?? (0, "0")
        }
    }
    private func draw() {
        guard let b = item?.button else { return }; let m = Tools.shared.monitor, big = NSFont.monospacedDigitSystemFont(ofSize: m.labels ? 10.5 : 12, weight: .medium), small = NSFont.systemFont(ofSize: 7.5, weight: .semibold)
        let l = m.items.map { ($0.short, Self.value($0)) }, w = l.map { t, v -> CGFloat in m.bars ? 14 : max(26, (v.1 as NSString).size(withAttributes: [.font: big]).width, m.labels ? (t as NSString).size(withAttributes: [.font: small]).width : 0) }
        let i = NSImage(size: NSSize(width: w.reduce(0, +) + CGFloat(max(0, l.count - 1)) * 7, height: 22), flipped: false) { _ in
            var x: CGFloat = 0
            for (n, (t, v)) in l.enumerated() {
                func put(_ s: String, _ f: NSFont, _ y: CGFloat) { let z = (s as NSString).size(withAttributes: [.font: f]); (s as NSString).draw(at: NSPoint(x: x + (w[n] - z.width) / 2, y: y), withAttributes: [.font: f, .foregroundColor: NSColor.black]) }
                if m.bars { let r = NSRect(x: x + 3.5, y: m.labels ? 9 : 3, width: 7, height: m.labels ? 11 : 16); NSColor.black.withAlphaComponent(0.25).setFill(); NSBezierPath(roundedRect: r, xRadius: 2, yRadius: 2).fill(); NSColor.black.setFill(); NSBezierPath(roundedRect: NSRect(x: r.minX, y: r.minY, width: r.width, height: max(1.5, r.height * min(1, max(0, v.0)))), xRadius: 2, yRadius: 2).fill(); if m.labels { put(String(t.prefix(3)), NSFont.systemFont(ofSize: 6.5, weight: .bold), 0) } }
                else if m.labels { put(t, small, 11.5); put(v.1, big, 0) } else { put(v.1, big, 3.5) }
                x += w[n] + 7
            }
            return true }
        i.isTemplate = true; i.accessibilityDescription = zip(m.items, l).map { "\($0.title) \($1.1.1)" }.joined(separator: ", "); b.image = i
    }
}

// MARK: Downloads

/// Follows the unfinished files browsers leave in the Downloads folder.
final class Downloads: ObservableObject {
    static let shared = Downloads()
    struct Item: Identifiable, Equatable { let id: String, name: String; var got: Int64, total: Int64?; var share: Double? { total.flatMap { $0 > 0 ? min(1, Double(got) / Double($0)) : nil } } }
    @Published private(set) var list: [Item] = []
    private var timer: Timer?
    static var folder: URL { let p = Tools.shared.monitor.downloadFolder; return p.isEmpty ? FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] : URL(fileURLWithPath: p, isDirectory: true) }
    func start() { guard timer == nil else { return }; timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in self?.look() }; timer?.tolerance = 0.4; look() }
    func stop() { timer?.invalidate(); timer = nil; list = [] }
    static let endings: Set<String> = ["crdownload", "download", "part", "opdownload"]
    static func scan(_ d: URL) -> [Item] {
        ((try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []).filter { endings.contains($0.pathExtension.lowercased()) }.compactMap { u in
            let name = u.deletingPathExtension().lastPathComponent, p = NSDictionary(contentsOf: u.appendingPathComponent("Info.plist"))
            // Safari keeps a small folder with the size already in it.
            if let p { let g = (p["DownloadEntryProgressBytesSoFar"] as? NSNumber)?.int64Value ?? 0, t = (p["DownloadEntryProgressTotalToLoad"] as? NSNumber)?.int64Value; return Item(id: u.path, name: name, got: g, total: t.flatMap { $0 > 0 ? $0 : nil }) }
            guard let m = (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate, Date().timeIntervalSince(m) < 120 else { return nil }; return Item(id: u.path, name: name.hasPrefix("Unconfirmed") ? "Download" : name, got: allocatedSize(u), total: nil)
        }.sorted { $0.name < $1.name }
    }
    private func look() {
        let d = Self.folder
        DispatchQueue.global(qos: .utility).async { let l = Self.scan(d)
            DispatchQueue.main.async { guard self.timer != nil else { return }
                for x in self.list where !l.contains(where: { $0.id == x.id }) { let u = d.appendingPathComponent(x.name); if FileManager.default.fileExists(atPath: u.path) || x.name == "Download" { Activities.shared.present(.notice("arrow.down.circle.fill", x.name, "Downloaded", warn: false), for: 4) } }
                if l != self.list { withAnimation(Theme.spring) { self.list = l } } } }
    }
}

/// Measures the connection with the tool built into macOS, which uses Apple's servers.
final class SpeedTest: ObservableObject {
    static let shared = SpeedTest()
    @Published var busy = false
    @Published var result: String?
    func start() {
        guard !busy else { return }; busy = true; result = nil
        DispatchQueue.global().async { let r = run("/usr/bin/networkQuality", ["-c"]), o = try? JSONSerialization.jsonObject(with: r.out) as? [String: Any], d = (o?["dl_throughput"] as? NSNumber)?.doubleValue, u = (o?["ul_throughput"] as? NSNumber)?.doubleValue
            DispatchQueue.main.async { self.busy = false; self.result = d.flatMap { d in u.map { String(format: "%.0f Mbps down, %.0f Mbps up", d / 1e6, $0 / 1e6) } } ?? "The test didn't finish. Check your connection." } }
    }
}

// MARK: Shortcuts and switches for everything above

extension Act {
    private static func k(_ c: Int, _ m: Int) -> Shortcut { Shortcut(code: UInt32(c), mods: UInt32(m)) }
    static let more: [Act] = [
        Act(id: "assistant.open", title: "Open the assistant", feat: .assistant, usual: k(0, ctlBit | optBit)) { Assistant.shared.toggle() },
        Act(id: "bar.open", title: "Open the command bar", feat: .commandBar, usual: k(11, ctlBit | optBit)) { CommandBar.shared.toggle() },
        Act(id: "color.pick", title: "Pick a color", feat: .colorPick, usual: k(35, ctlBit | optBit)) { ColorPick.start() },
        Act(id: "text.scan", title: "Copy text from the screen", feat: .textScan, usual: k(19, cmdBit | shiftBit)) { Capture.shared.begin(.text) },
        Act(id: "shot.area", title: "Capture an area or window", feat: .screenshot, usual: k(1, ctlBit | optBit)) { Capture.shared.begin(.shot) },
        Act(id: "shot.screen", title: "Capture the whole screen", feat: .screenshot, usual: nil) { Capture.shared.whole() },
        Act(id: "shot.long", title: "Capture a scrolling page", feat: .screenshot, usual: nil) { Capture.shared.begin(.long) },
        Act(id: "rec.toggle", title: "Start or stop recording", feat: .recorder, usual: k(18, ctlBit | optBit)) { Recorder.shared.toggle() },
        Act(id: "rec.pause", title: "Pause recording", feat: .recorder, usual: nil) { Recorder.shared.pause() },
        Act(id: "rec.sound", title: "Record sound only", feat: .recorder, usual: nil) { SoundTake.shared.toggle() },
        Act(id: "emoji.open", title: "Choose an emoji", feat: .commandBar, usual: nil) { CommandBar.shared.emoji() },
        Act(id: "mic.toggle", title: "Mute or unmute the microphone", feat: .micKey, usual: k(46, ctlBit | optBit)) { MicMute.shared.toggle() },
        Act(id: "awake.toggle", title: "Keep awake on or off", feat: .awakeRules, usual: nil) { if Power.shared.awake { Awake.shared.stop() } else { Awake.shared.start(minutes: Tools.shared.energy.rules.minutes) } },
        Act(id: "screen.off", title: "Turn off the display with the pointer", feat: .displays, usual: nil) { ScreenSwitch.shared.turnOffHere() },
        Act(id: "screens.on", title: "Turn every display back on", feat: .displays, usual: nil) { ScreenSwitch.shared.all() }]
    // Carbon's names for the modifier keys.
    private static let cmdBit = 256, shiftBit = 512, optBit = 2048, ctlBit = 4096
    static let moreLifecycle: [Feat: (Bool) -> Void] = [
        .mixer: { $0 ? Mixer.shared.start() : Mixer.shared.stop() }, .micKey: { if !$0 { MicMute.shared.release() } }, .displays: { if $0 { Displays.shared.start() } else { ScreenSwitch.shared.all(); Displays.shared.stop() } },
        .movingCovers: { $0 ? MovingCovers.shared.start() : MovingCovers.shared.stop() }, .appUpdates: { $0 ? AppUpdates.shared.start() : AppUpdates.shared.stop() }, .readouts: { _ in Readings.shared.refresh() },
        .lyrics: { $0 ? Lyrics.shared.start() : Lyrics.shared.stop() }, .downloads: { $0 ? Downloads.shared.start() : Downloads.shared.stop() }, .weather: { $0 ? Weather.shared.start() : Weather.shared.stop() }]
    static func soundChanged() { SoundDesk.shared.refresh(); if Tools.shared.has(.mixer) { Mixer.shared.refresh() } }
    static func energyChanged() { Awake.shared.refresh() }
    static func monitorChanged() { Readings.shared.refresh(); MovingCovers.shared.refresh() }
}
