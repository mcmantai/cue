import CoreGraphics
import Foundation
import Testing
@testable import CueCore

/// A Mac where Mail is running, ⌘Space belongs to Spotlight, and ⌃⌥Z to another app.
@MainActor class FakeMac: Mac {
    var systemDark = true
    var opaque = false
    var still = false
    var accent: UInt32 = 0x4c9dff
    var login = Login.off
    var updatable = true
    var bound: Hotkey?
    var reposBound: Hotkey?
    /// What Cue asked for, in order.
    var asked: [String] = []

    func open(_ path: String) { asked.append("open \(path)") }
    func reveal(_ path: String) { asked.append("reveal \(path)") }
    /// The names of the editors and terminals it has.
    var openers = ["VS Code", "Xcode", "Warp", "Terminal", "Rider"]
    func has(_ app: Opener) -> Bool { openers.contains(app.name) }
    func open(_ folder: String, in app: Opener) { asked.append("\(app.name) \(folder)") }
    func chooseApp(_ slot: Slot) { asked.append("choose \(slot)") }
    func chooseFolder(_ now: String?) { asked.append("choose \(now ?? "")") }
    func findRepos(_ folder: String) { asked.append("find \(folder)") }
    func copy(_ text: String) { asked.append("copy \(text)") }
    func browse(_ url: URL) { asked.append("browse \(url.absoluteString)") }
    var decimal = "."
    func running(_ path: String) -> Bool { path == "/Applications/Mail.app" }
    func running(among paths: [String]) -> Set<String> { Set(paths.filter(running)) }
    func quit(_ path: String) { asked.append("quit \(path)") }
    func appName(_ path: String) -> String { path == "/Applications/FindMy.app" ? "Find My" : "" }
    func iconColor(_ path: String) -> UInt32 { ["/Applications/Mail.app": 0x3399ff, "/Applications/Notes.app": 0xffcc00][path] ?? 0 }
    func learnColor(_ path: String) {}
    func place(_ size: CGSize) -> CGPoint { CGPoint(x: 10, y: 20) }
    func setLogin(_ on: Bool) -> Bool { login = on ? .on : .off; return true }
    func openLoginSettings() {}
    func bind(_ hotkey: Hotkey?, for opens: Opens) -> Bool {
        if hotkey == Hotkey(code: 6, mods: [.ctrl, .opt]) { return false }
        if opens == .cue { bound = hotkey } else { reposBound = hotkey }
        return true
    }
    func taken(_ hotkey: Hotkey) -> Bool { hotkey == Hotkey(code: 49, mods: .cmd) }
    func keyText(_ code: UInt32) -> String { "K" }
    func watchUpdates(_ on: Bool) { asked.append("watch \(on)") }
    func checkUpdate() { asked.append("check") }
    func installUpdate() { asked.append("install") }
    func getNotes(_ version: String) { asked.append("notes \(version)") }
    func after(_ seconds: Double, _ message: Message) {}
    func quitCue() { asked.append("quit Cue") }
}

final class FakeFiles: Files {
    var files: [String: Data] = [:]
    var folders: Set<String> = []
    var full = false

    func put(_ path: String) {
        var p = path
        while p != "/" && !p.isEmpty { folders.insert(p); p = (p as NSString).deletingLastPathComponent }
    }
    func list(_ dir: String) -> [String]? {
        guard folders.contains(dir) else { return nil }
        return folders.filter { ($0 as NSString).deletingLastPathComponent == dir }.map { ($0 as NSString).lastPathComponent }.sorted()
    }
    func isFolder(_ path: String) -> Bool { folders.contains(path) }
    func exists(_ path: String) -> Bool { folders.contains(path) || files[path] != nil }
    func read(_ path: String) -> Data? { files[path] }
    func write(_ data: Data, to path: String) -> Bool { if !full { files[path] = data }; return !full }
    func text(_ path: String) -> String? { files[path].map { String(decoding: $0, as: UTF8.self) } }
}

let folder = "/me/Library/Application Support/app.cue.launcher"

/// Cue as it is after its shortcut was pressed.
@MainActor final class Bench {
    let mac: FakeMac, files = FakeFiles()
    let s: Launcher

    init(more: [String] = [], mac: FakeMac = FakeMac()) {
        self.mac = mac
        for name in ["Notes", "Safari", "Visual Studio Code", "Calendar", "Mail", "Maps", "Music", "Photos", "Preview", "Terminal"] + more {
            files.put("/Applications/\(name).app/Contents")
        }
        files.put("/Applications/Python 3/IDLE.app")
        files.put("/Applications/Safari.app/Contents/Helper.app")
        s = Launcher(home: "/me", version: "0.0.7", dev: false, mac: mac, files: files)
        s.start()
    }

    var saved: Prefs { Prefs.load(home: "/me", files: files) }

    func press(_ key: Key, _ mods: Mods = []) { if let m = s.message(for: key, mods) { s.send(m) } }
    /// Types after what is already there.
    func type(_ text: String) { s.send(.typed((s.naming.isEmpty ? s.query : s.draft) + text)) }
    func backspace() { s.send(.typed(String((s.naming.isEmpty ? s.query : s.draft).dropLast()))) }
    func clear() { s.send(.typed("")) }
    func toggle() { s.send(.toggle) }
    func reopen() { toggle(); toggle() }
    func open(_ query: String) { type(query); press(.enter); toggle() }

    /// Chooses an action for the selected app, as a user would.
    func choose(_ a: Action) {
        press(.char("k"), .cmd)
        guard let n = s.actions.firstIndex(of: a) else { Issue.record("no such action"); return }
        for _ in 0..<n { press(.down) }
        press(.enter)
    }

    func name(_ i: Int) -> String { s.title(s.found[i]) }
    var names: [String] { s.found.map(s.title) }
}
