import Foundation
import Network
import Security

/// Small secrets, kept in this Mac's own keychain. They never sync and never land in exported settings.
/// A small program of its own keeps them (see Sources/Key). It stays the same from version to version, so macOS never asks for a password after an update.
enum Secrets {
    private static let line: NSXPCConnection = { let c = NSXPCConnection(serviceName: "app.cove.key"); c.remoteObjectInterface = NSXPCInterface(with: OnsetKeys.self); c.resume(); return c }()
    private static func name(_ n: String) -> String { (Bundle.main.bundleIdentifier ?? "app.cove.Cove") + "." + n }
    private static func ask(_ f: (OnsetKeys) -> Void) { if let k = line.synchronousRemoteObjectProxyWithErrorHandler({ _ in }) as? OnsetKeys { f(k) } }
    static func read(_ n: String) -> Data? { var d: Data?; ask { $0.read(name(n)) { d = $0 } }; return d }
    @discardableResult static func write(_ d: Data?, _ n: String) -> Bool { var ok = false; ask { $0.write(d, name: name(n)) { ok = $0 } }; return ok }
    /// Face Unlock and shared links are gone, and so is what they kept: the face, the Mac password and the storage key.
    static func move() {
        let done = "secrets.face.gone"; guard !KeyTap.quiet, !UserDefaults.standard.bool(forKey: done) else { return }
        DispatchQueue.global(qos: .utility).async {
            for n in ["storage", "face"] { onset_drop_old_secret(name(n)) }
            // So are Claude and ChatGPT in the assistant.
            let gone = ["login", "face3", "face2", "storage", "mind.claude", "mind.openai"].map { write(nil, $0) }; if gone.prefix(2).allSatisfy({ $0 }) { UserDefaults.standard.set(true, forKey: done) }
        }
    }
}
