import AppKit
import CueCore

/// What the released Cue is called by macOS. Cue Dev, which build.sh makes, has another identifier.
nonisolated let bundleID = "app.cue.launcher"

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var launcher: Launcher!
    private var window: Window!
    private var theme: NSKeyValueObservation?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = menus()
        let mac = LiveMac()
        let bundle = Bundle.main
        launcher = Launcher(
            home: NSHomeDirectory(),
            version: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0",
            // Every copy but the released Cue, so that none of them touches its settings.
            dev: bundle.bundleIdentifier != bundleID, mac: mac, files: Disk())
        mac.send = { [unowned launcher] in launcher!.send($0) }
        window = Window(launcher)
        launcher.changed = { [unowned window] in window!.draw() }
        theme = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.launcher.send(.themeChanged) }
        }
        // Whether macOS started Cue because the user logged in.
        let event = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = event?.eventID == kAEOpenApplication && event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        launcher.start(settings: CommandLine.arguments.contains("--settings"), atLogin: atLogin)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        launcher.send(.reopen)
        return false
    }

    /// Never seen, since Cue has no menu bar, but its shortcuts work in the search field.
    private func menus() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")
        let cue = NSMenu()
        cue.addItem(withTitle: "Quit Cue", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        let bar = NSMenu()
        for menu in [cue, edit] { bar.addItem(withTitle: menu.title, action: nil, keyEquivalent: "").submenu = menu }
        return bar
    }
}
