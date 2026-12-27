import AppKit
import Carbon
import CueCore
import ServiceManagement

struct Disk: Files {
    func list(_ dir: String) -> [String]? { try? FileManager.default.contentsOfDirectory(atPath: dir) }
    func isFolder(_ path: String) -> Bool { (try? FileManager.default.attributesOfItem(atPath: path))?[.type] as? FileAttributeType == .typeDirectory }
    func exists(_ path: String) -> Bool { FileManager.default.fileExists(atPath: path) }
    func read(_ path: String) -> Data? { FileManager.default.contents(atPath: path) }
    func write(_ data: Data, to path: String) -> Bool {
        let file = URL(filePath: path)
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: file, options: .atomic)
            return true
        } catch { return false }
    }
}

final class LiveMac: Mac {
    var send: (Message) -> Void = { _ in }
    private lazy var updater = Updater { [unowned self] in send($0) }
    private lazy var shortcut = Shortcut { [unowned self] in send(.toggle) }

    var systemDark: Bool { NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }
    var opaque: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency }
    var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    // MARK: Apps

    func open(_ path: String) {
        NSWorkspace.shared.openApplication(at: URL(filePath: path), configuration: .init()) { _, error in
            if error != nil { Task { @MainActor in self.send(.openFailed) } }
        }
    }

    func reveal(_ path: String) {
        // Told once Cue is away, so that it can come back to say so.
        guard FileManager.default.fileExists(atPath: path) else { Task { send(.openFailed) }; return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: path)])
    }

    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func browse(_ url: URL) {
        NSWorkspace.shared.open(url, configuration: .init()) { _, error in
            if error != nil { Task { @MainActor in self.send(.openFailed) } }
        }
    }

    var decimal: String { Locale.current.decimalSeparator ?? "." }

    /// The copies of an app that are running, by its identifier: macOS may run it from another path than
    /// the one it is listed at, as it does with Safari. None for Finder, which is always there.
    private func copies(_ path: String) -> [NSRunningApplication] {
        guard let id = Bundle(path: path)?.bundleIdentifier, id != "com.apple.finder" else { return [] }
        return NSRunningApplication.runningApplications(withBundleIdentifier: id)
    }

    func running(_ path: String) -> Bool { !copies(path).isEmpty }

    /// The identifiers of the apps, remembered since reading them takes a moment.
    private var ids: [String: String] = [:]

    func running(among paths: [String]) -> Set<String> {
        let live = Set(NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap(\.bundleIdentifier))
        return Set(paths.filter { path in
            if ids[path] == nil { ids[path] = Bundle(path: path)?.bundleIdentifier ?? "" }
            return live.contains(ids[path]!)
        })
    }

    /// Asks, as Quit in the app's own menu does, so that it can offer to save first.
    func quit(_ path: String) { for app in copies(path) { app.terminate() } }

    /// Remembered, since asking takes long enough to notice for all of them.
    private var names: [String: String] = [:]

    func appName(_ path: String) -> String {
        if let name = names[path] { return name }
        var name = FileManager.default.displayName(atPath: path)
        // There when Finder is set to show every extension.
        if name.lowercased().hasSuffix(".app") { name.removeLast(4) }
        names[path] = name
        return name
    }

    // MARK: Colours

    private var colors: [String: UInt32] = [:]
    private var unlearned: [String] = []

    func iconColor(_ path: String) -> UInt32 {
        if let color = colors[path] { return color }
        let color = autoreleasepool { CueApp.iconColor(icon(of: path)) }
        colors[path] = color
        return color
    }

    /// One icon at a time with a pause after each, so that typing never waits for more than one.
    func learnColor(_ path: String) {
        guard colors[path] == nil && !unlearned.contains(path) else { return }
        unlearned.append(path)
        guard unlearned.count == 1 else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            while let path = unlearned.first {
                _ = iconColor(path)
                unlearned.removeFirst()
                try? await Task.sleep(for: .milliseconds(20))
            }
        }
    }

    // MARK: The window

    /// Centred, a little above the middle.
    func place(_ size: CGSize) -> CGPoint {
        let at = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(at, $0.frame, false) }) ?? .main else { return .zero }
        let r = screen.visibleFrame
        return CGPoint(x: (r.midX - size.width / 2).rounded(), y: (r.minY + (r.height - size.height) * 0.62).rounded())
    }

    // MARK: Opening at login

    var login: Login {
        guard Bundle.main.bundleIdentifier != nil else { return .unavailable }
        return switch SMAppService.mainApp.status {
        case .enabled: .on
        case .requiresApproval: .needsApproval
        default: .off
        }
    }

    func setLogin(_ on: Bool) -> Bool {
        guard Bundle.main.bundleIdentifier != nil else { return false }
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            return true
        } catch {
            NSLog("Cue: launch at login: %@", "\(error)")
            return false
        }
    }

    func openLoginSettings() { SMAppService.openSystemSettingsLoginItems() }

    // MARK: The shortcut

    func bind(_ hotkey: Hotkey?) -> Bool { shortcut.bind(hotkey) }
    func taken(_ hotkey: Hotkey) -> Bool { Shortcut.taken(hotkey) }
    func keyText(_ code: UInt32) -> String { Shortcut.text(code) }

    // MARK: Updates

    var updatable: Bool { Updater.possible }
    func watchUpdates(_ on: Bool) { updater.watch(on) }
    func checkUpdate() { updater.check() }
    func installUpdate() { updater.install() }
    func getNotes(_ version: String) { updater.getNotes(version) }

    func after(_ seconds: Double, _ message: Message) {
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            send(message)
        }
    }

    func quitCue() { NSApp.terminate(nil) }
}
