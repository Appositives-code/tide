import AppKit
import CryptoKit
import Network
import SwiftUI

/// Small things about this Mac's network and its files.
enum Net {
    static func thumb(_ u: URL) -> NSImage? {
        guard let s = CGImageSourceCreateWithURL(u as CFURL, nil), let c = CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 160] as CFDictionary) else { return nil }
        return NSImage(cgImage: c, size: NSSize(width: c.width, height: c.height))
    }
    /// This Mac's address on Wi-Fi or Ethernet, leaving out VPNs.
    static func address() -> String? {
        var list: UnsafeMutablePointer<ifaddrs>?; guard getifaddrs(&list) == 0 else { return nil }; defer { freeifaddrs(list) }
        var found: [(String, String)] = [], at = list
        while let i = at {
            at = i.pointee.ifa_next
            let f = Int32(bitPattern: i.pointee.ifa_flags), name = String(cString: i.pointee.ifa_name)
            guard f & IFF_UP != 0, f & IFF_RUNNING != 0, name.hasPrefix("en"), let a = i.pointee.ifa_addr, a.pointee.sa_family == UInt8(AF_INET) else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(a, socklen_t(a.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let s = String(cString: host); if !s.hasPrefix("169.254") { found.append((name, s)) }
        }
        return found.min { $0.0.localizedStandardCompare($1.0) == .orderedAscending }?.1
    }
}
