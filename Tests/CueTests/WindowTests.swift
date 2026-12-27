import AppKit
import Testing
@testable import CueApp
@testable import CueCore

/// Real keys, clicks and typing on the window.
@MainActor @Suite(.serialized) struct WindowTests {
    let b = Bench()
    let window: Window
    var s: Launcher { b.s }

    init() {
        _ = NSApplication.shared
        window = Window(b.s)
        s.changed = { [window] in window.draw() }
        window.draw()
    }

    func key(_ code: UInt16, _ characters: String = "", _ mods: NSEvent.ModifierFlags = []) {
        let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: mods, timestamp: 0, windowNumber: window.panel.windowNumber, context: nil,
                                 characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code)!
        if !window.take(e) { window.panel.sendEvent(e) }
    }

    /// `y` is from the top of the window.
    func click(_ x: CGFloat, _ y: CGFloat) {
        for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.panel.sendEvent(NSEvent.mouseEvent(with: kind, location: CGPoint(x: x, y: window.panel.frame.height - y), modifierFlags: [], timestamp: 0,
                                                      windowNumber: window.panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
        }
    }

    @Test func typingGoesToTheSearchAndKeysToTheLauncher() {
        key(1, "s"); key(17, "t")
        #expect(s.query == "st" && b.names == ["Visual Studio Code"])
        key(53)
        #expect(!s.shown && !window.panel.isVisible)
        s.send(.toggle)
        #expect(window.panel.isVisible && window.search.field.stringValue.isEmpty)
        key(125)
        #expect(s.selected == 1)
        key(40, "k", .command)
        #expect(s.menu)
        // Behind the menu nothing is typed, and after it typing goes on where it was.
        key(1, "s")
        #expect(s.query.isEmpty)
        key(53)
        key(46, "m")
        #expect(!s.menu && s.query == "m")
        s.send(.hide)
    }

    @Test func theWindowIsAsHighAsTheLauncherSays() {
        for q in ["", "ma", "zzz"] {
            s.send(.typed(q))
            #expect(window.panel.frame == s.frame && window.search.field.stringValue == q)
        }
        s.send(.openSettings)
        #expect(window.panel.frame.height == Launcher.height)
        s.send(.hide)
    }

    @Test func aClickOpensTheAppUnderItAndTheLinesAboveAppsDoNothing() {
        s.prefs.favorites = ["/Applications/Safari.app"]
        s.prefs.recent = ["/Applications/Mail.app"]
        s.send(.typed(""))
        let list = Launcher.top + 9
        click(200, list + Launcher.head / 2)
        #expect(s.shown)
        // The third app, under the third line.
        click(200, list + Launcher.head * 3 + Launcher.row * 2.5)
        #expect(!s.shown && b.mac.asked.last == "open /Applications/Calendar.app")
    }

    @Test func theListScrollsWithTheSelection() {
        for _ in 0..<9 { key(125) }
        #expect(s.offset > 0 && window.search.results.contentView.bounds.minY == s.offset)
        window.search.results.contentView.scroll(to: CGPoint(x: 0, y: 40))
        #expect(s.offset == 40 && s.selected == 9)
        s.send(.hide)
    }

    @Test func holdingCommandShowsTheNumbersAndPressingOneOpensItsApp() {
        func hold(_ mods: NSEvent.ModifierFlags) {
            window.hold(NSEvent.keyEvent(with: .flagsChanged, location: .zero, modifierFlags: mods, timestamp: 0, windowNumber: window.panel.windowNumber,
                                         context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: 55)!)
        }
        hold(.command)
        #expect(s.number(1) == 2)
        hold([.command, .shift])
        #expect(s.number(1) == nil)
        hold(.command)
        // The second key of the row, whatever it types.
        key(19, "é", .command)
        #expect(!s.shown && b.mac.asked.last == "open /Applications/Python 3/IDLE.app")
    }

    @Test func aShortcutIsRecordedFromTheKeyboard() {
        key(43, ",", .command)
        #expect(s.page == .settings)
        s.send(.record)
        key(40, "k", [.control, .option])
        #expect(!s.recording && s.prefs.hotkey == Hotkey(code: 40, mods: [.ctrl, .opt]))
        s.send(.record)
        key(53)
        #expect(!s.recording && s.page == .settings)
        s.send(.hide)
    }

    @Test func clickingAChoiceInTheSettingsChoosesIt() {
        s.send(.openSettings)
        func press(_ name: String) {
            func find(_ v: NSView) -> Press? { (v as? Press).flatMap { $0.accessibilityLabel() == name ? $0 : nil } ?? v.subviews.lazy.compactMap(find).first }
            #expect(window.panel.contentView.flatMap(find)?.accessibilityPerformPress() == true)
        }
        for t in Theme.allCases { press(t.rawValue); #expect(s.prefs.theme == t) }
        for e in Engine.allCases { press(e.rawValue); #expect(s.engine == e) }
        s.send(.hide)
    }

    @Test func clicksOnTheMenuDoWhatTheySayAndBesideItCloseIt() {
        key(40, "k", .command)
        click(100, 200)
        #expect(!s.menu && s.shown)
        key(40, "k", .command)
        // The third action: copy path.
        let top = window.panel.frame.height - Launcher.menuRise - s.menuHeight + Launcher.menuPad + Launcher.menuTitle
        click(Launcher.width - 100, top + Launcher.menuItem * 2.5)
        #expect(!s.shown && b.mac.asked.last == "copy /Applications/Calendar.app")
    }
}
