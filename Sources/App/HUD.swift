import AppKit
import CoreAudio
import SwiftUI

final class Volume {
    static let shared = Volume()
    private var device: AudioObjectID = 0
    private var listening: AudioObjectID = 0
    private var last: (Float, Bool) = (-1, false)
    private static func addr(_ s: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioDevicePropertyScopeOutput) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: s, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
    private static let vmvc = AudioObjectPropertySelector(0x766D7663) // 'vmvc', the slider macOS itself uses
    private lazy var onChange: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.changed() }

    func start() {
        var a = Self.addr(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &a, .main) { [weak self] _, _ in self?.attach() }
        attach()
    }
    private func attach() {
        var a = Self.addr(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal)
        var d: AudioObjectID = 0, n = UInt32(MemoryLayout<AudioObjectID>.size)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &n, &d)
        guard d != listening else { return }
        for sel in [Self.vmvc, kAudioDevicePropertyMute] {
            var p = Self.addr(sel)
            if listening != 0 { AudioObjectRemovePropertyListenerBlock(listening, &p, .main, onChange) }
            if d != 0 { AudioObjectAddPropertyListenerBlock(d, &p, .main, onChange) }
        }
        device = d; listening = d
        last = (level ?? -1, muted)
    }
    var level: Float? {
        var a = Self.addr(Self.vmvc), v: Float = 0, n = UInt32(4)
        guard AudioObjectHasProperty(device, &a), AudioObjectGetPropertyData(device, &a, 0, nil, &n, &v) == noErr else { return nil }
        return v
    }
    var muted: Bool {
        var a = Self.addr(kAudioDevicePropertyMute), v: UInt32 = 0, n = UInt32(4)
        guard AudioObjectHasProperty(device, &a), AudioObjectGetPropertyData(device, &a, 0, nil, &n, &v) == noErr else { return false }
        return v != 0
    }
    func set(_ v: Float) -> Bool {
        var a = Self.addr(Self.vmvc), x = min(1, max(0, v)), can: DarwinBoolean = false
        guard AudioObjectIsPropertySettable(device, &a, &can) == noErr, can.boolValue else { return false }
        return AudioObjectSetPropertyData(device, &a, 0, nil, 4, &x) == noErr
    }
    func setMuted(_ m: Bool) -> Bool {
        var a = Self.addr(kAudioDevicePropertyMute), x: UInt32 = m ? 1 : 0, can: DarwinBoolean = false
        guard AudioObjectHasProperty(device, &a), AudioObjectIsPropertySettable(device, &a, &can) == noErr, can.boolValue else { return false }
        return AudioObjectSetPropertyData(device, &a, 0, nil, 4, &x) == noErr
    }
    private func changed() {
        guard let v = level else { return }
        let m = muted
        if abs(v - last.0) > 0.002 || m != last.1 { last = (v, m); if Prefs.shared.replaceHUD { show() } }
    }
    func show() {
        guard let v = level else { return }
        Activities.shared.present(.level(.volume, Double(v), muted: muted || v == 0), for: 1.5)
    }
}

/// The Accessibility permission, and whether a check is running.
enum KeyTap {
    static var trusted: Bool { AXIsProcessTrusted() }
    /// The checks turn permission prompts off.
    static var quiet = false
    static func ask() { guard !quiet else { return }; _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) }
    static var builtInDisplay: CGDirectDisplayID? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16), n: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &n)
        return ids.prefix(Int(n)).first { CGDisplayIsBuiltin($0) != 0 }
    }
}
