import AppKit
import Testing
@testable import CueApp
@testable import CueCore

/// Real keys, clicks and typing on the window. Every test that opens one is here, one after another, as Cue goes away when another window gets the keyboard.
@MainActor @Suite(.serialized) struct WindowTests {
    let b = Bench()
    let window: Window
    var s: Launcher { b.s }

    init() {
        _ = NSApplication.shared
        // Everything is where it goes at once, unless a test is about how it gets there.
        b.mac.still = true
        b.s.still = true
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
        #expect(s.query == "st" && b.name(0) == "Visual Studio Code")
        key(53)
        #expect(s.shown && window.search.field.stringValue.isEmpty)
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
            #expect(window.panel.frame == s.frame(height: s.listHeight) && window.search.field.stringValue == q)
        }
        s.send(.openSettings)
        // A page is as high as what is on it, and its top stays put.
        let settings = window.panel.frame
        #expect(window.panel.frame == s.frame(height: s.listHeight) && settings.maxY == 20 + Launcher.height)
        s.send(.openNotes)
        s.send(.notes("One line."))
        #expect(window.panel.frame.height < settings.height)
        // A long one scrolls.
        s.send(.notes((0..<60).map { "- Line \($0)" }.joined(separator: "\n")))
        #expect(window.panel.frame.height == Launcher.height)
        s.send(.back)
        #expect(window.panel.frame == settings)
        s.send(.back)
        #expect(window.panel.frame == s.frame(height: s.listHeight))
        s.send(.hide)
    }

    @Test func aClickOpensTheAppUnderItAndTheLinesAboveAppsDoNothing() {
        s.prefs.favorites = ["Safari", "Mail", "Maps"].map { "/Applications/\($0).app" }
        s.send(.typed(""))
        let list = Launcher.top
        click(200, list + Launcher.head / 2)
        #expect(s.shown)
        // The third app.
        click(200, list + Launcher.head + Launcher.row * 2.5)
        #expect(!s.shown && b.mac.asked.last == "open /Applications/Maps.app")
    }

    /// Has the window move, by hand.
    func moving() {
        b.mac.still = false
        s.still = false
    }
    /// How far the highlight is from the middle of the selected row.
    var off: Double { abs(window.glide.band.x - window.search.spot.y) }

    @Test func theHighlightGlidesToTheSelectedAppAndStaysOnItWhileTheListScrolls() {
        moving()
        key(125)
        #expect(off > 40)
        window.advance(0.3)
        #expect(off < 1)
        // Scrolled by the trackpad it goes along at once.
        window.search.results.contentView.scroll(to: CGPoint(x: 0, y: 40))
        #expect(s.offset == 40 && off < 1)
        // While typing it is on the first match at once.
        window.advance(1)
        key(46, "m")
        #expect(off == 0)
        s.send(.hide)
        #expect(window.glide.still)
    }

    @Test func theWindowGrowsToAnotherPageWhileKeysAlreadyGoThere() {
        moving()
        let list = window.panel.frame
        key(43, ",", .command)
        // The list goes first, as it was, and only then are the settings there.
        #expect(window.panel.frame == list && s.page == .settings && window.search.shown.list.page == .settings)
        window.advance(0.03)
        #expect(window.panel.frame == list && !window.search.results.isHidden && window.search.alphaValue < 0.9)
        window.advance(0.06)
        #expect(window.search.results.isHidden)
        let between = window.panel.frame.height
        #expect(between > list.height && between < s.listHeight && window.panel.frame.maxY == list.maxY)
        // On its way what is typed is for the new page.
        key(17, "t")
        #expect(s.filter == "t" && window.panel.frame.height == s.listHeight)
        key(53)
        key(53)
        #expect(s.page == .search)
        window.advance(1)
        #expect(window.panel.frame == list && window.search.alphaValue == 1 && window.search.frame.origin == .zero && window.glide.still)
        s.send(.hide)
    }

    @Test func aKeyWhileAPageGoesIsForTheNextOne() {
        moving()
        key(1, "s")
        window.advance(1)
        key(43, ",", .command)
        window.advance(0.02)
        #expect(!window.search.results.isHidden)
        key(17, "t")
        #expect(s.filter == "t" && window.search.results.isHidden && window.search.alphaValue == 1)
        // Hidden halfway, it opens as it should.
        key(53)
        key(53)
        window.advance(0.02)
        s.send(.hide)
        s.send(.toggle)
        #expect(s.page == .search && !window.search.results.isHidden && window.search.alphaValue == 1 && window.search.frame.origin == .zero)
        s.send(.hide)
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
        // They are only there on the setting that is selected.
        key(125)
        key(36)
        #expect(s.page == .appearance)
        for t in Theme.allCases { press(t.rawValue); #expect(s.prefs.theme == t) }
        key(125)
        for c in Coloring.allCases { press(c.rawValue); #expect(s.coloring == c) }
        press("One color")
        key(125)
        for c in Swatch.allCases { press(c.rawValue); #expect(s.swatch == c) }
        key(125)
        for on in [false, true] { press(on ? "On" : "Off"); #expect(s.glows == on) }
        key(125)
        for solid in [true, false] { press(solid ? "Solid" : "Glass"); #expect(s.opaque == solid) }
        key(53)
        key(125)
        key(125)
        for e in Engine.allCases { press(e.rawValue); #expect(s.engine == e) }
        s.send(.hide)
    }

    @Test func aClickInTheSettingsAndTypingInYourAppsDoWhatTheySay() {
        key(43, ",", .command)
        // "Your apps" is the fifth, below two lines.
        let y = Launcher.top + Launcher.head * 2 + Launcher.settingRow * 4.5
        click(200, y)
        #expect(s.page == .yours)
        for (code, letter) in [(45, "n"), (31, "o"), (17, "t")] as [(UInt16, String)] { key(code, letter) }
        #expect(s.filter == "not" && s.yours.count == 1)
        key(124)
        key(36)
        // The alias goes in a field of its own, on the row.
        for (code, letter) in [(0, "a"), (11, "b")] as [(UInt16, String)] { key(code, letter) }
        #expect(s.draft == "ab" && s.filter == "not" && window.search.field.stringValue == "not")
        key(36)
        #expect(s.alias("/Applications/Notes.app") == "ab")
        key(45, "n")
        #expect(s.filter == "notn")
        key(53)
        key(53)
        #expect(s.page == .settings)
        s.send(.hide)
    }

    @Test func theFieldSaysWhatThePageIsForAlsoWhenItWasOpenedByTyping() {
        /// What is seen while the field has the keyboard, which macOS keeps apart from the field's own.
        func hint() -> String? {
            let field = window.search.field
            guard let editor = field.currentEditor(), editor.responds(to: Selector(("placeholderAttributedString"))) else { return field.placeholderAttributedString?.string }
            return (editor.value(forKey: "placeholderAttributedString") as? NSAttributedString)?.string
        }
        #expect(hint() == "Apps, math or the web")
        for c in "cue s" { key(0, String(c)) }
        key(36)
        #expect(s.page == .settings && hint() == "Search settings")
        for c in "you" { key(0, String(c)) }
        key(36)
        #expect(s.page == .yours && hint() == "Find any app")
        key(53)
        #expect(hint() == "Search settings")
        // Back to what was typed, which is then taken away letter by letter.
        key(53)
        #expect(s.page == .search && s.query == "cue s")
        for _ in 0..<5 { key(51, "\u{7f}") }
        #expect(s.query.isEmpty && hint() == "Apps, math or the web")
        s.send(.hide)
    }

    @Test func theUpdatePageSaysWhenItIsUpdating() {
        func says(_ text: String) -> Bool {
            func find(_ v: NSView) -> Bool { (v as? NSTextField)?.stringValue == text || v.subviews.contains(where: find) }
            return window.panel.contentView.map(find) == true
        }
        s.send(.updateChecked(version: "9.0.0", notes: ""))
        #expect(says("9.0.0 is ready"))
        s.send(.openUpdate)
        #expect(says("Cue 9.0.0 is ready"))
        // The way back is on it too.
        func has(_ v: NSView) -> Bool { v is Back || v.subviews.contains(where: has) }
        #expect(window.panel.contentView.map(has) == true)
        s.send(.update)
        #expect(says("Updating to 9.0.0…") && !says("Cue 9.0.0 is ready"))
        s.send(.updateFailed(.network))
        #expect(says("Cue 9.0.0 is ready") && says("Try again"))
        s.send(.hide)
    }

    @Test func clicksOnTheMenuDoWhatTheySayAndBesideItCloseIt() {
        let sheet = window.search.more.sheet
        key(40, "k", .command)
        #expect(sheet.isVisible && sheet.parent === window.panel && sheet.frame.height == s.menuHeight)
        click(300, 100)
        #expect(!s.menu && s.shown && !sheet.isVisible)
        // It goes with the search, too.
        key(40, "k", .command)
        s.send(.openSettings)
        #expect(!sheet.isVisible)
        s.send(.back)
        key(40, "k", .command)
        // The third action: copy path.
        for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let at = CGPoint(x: 100, y: s.menuHeight - Launcher.menuPad - Launcher.menuItem * 2.5)
            sheet.sendEvent(NSEvent.mouseEvent(with: kind, location: at, modifierFlags: [], timestamp: 0, windowNumber: sheet.windowNumber, context: nil,
                                               eventNumber: 0, clickCount: 1, pressure: 1)!)
        }
        #expect(!s.shown && !sheet.isVisible && b.mac.asked.last == "copy /Applications/Calendar.app")
    }

    @Test func theWindowShowsTheReposAndTheirTools() throws {
        s.prefs.folder = "/me/Code"
        s.send(.repos("/me/Code", ["cue", "dotfiles"].map { Repo(name: $0, path: "/me/Code/\($0)", folder: "Code", page: URL(string: "https://github.com/me/\($0)")) }))
        for c in "repos" { key(0, String(c)) }
        key(36)
        #expect(s.inside && window.panel.frame.height == s.listHeight && window.search.shown.list.inside)
        func all(_ v: NSView) -> [NSView] { [v] + v.subviews.flatMap(all) }
        func tools() throws -> Tools { try #require(all(window.panel.contentView!).compactMap { $0 as? Tools }.first { !$0.isHiddenOrHasHiddenAncestor }) }
        #expect(try tools().subviews.count == 4 && tools().frame.maxX == tools().superview!.bounds.width - 5)
        // The arrow is for the text until the caret is at its end.
        for c in "cue" { key(0, String(c)) }
        window.search.field.currentEditor()?.selectedRange = NSRange(location: 1, length: 0)
        #expect(!window.search.atEnd)
        window.search.field.currentEditor()?.selectedRange = NSRange(location: 3, length: 0)
        #expect(window.search.atEnd)
        // Clicking a tool opens the repo with it.
        #expect(try (tools().subviews[1] as? Press)?.accessibilityPerformPress() == true && b.mac.asked.last == "Terminal /me/Code/cue")
    }

    @Test func theWindowShowsTheTerminalsToPickFrom() {
        s.prefs.folder = "/me/Code"
        s.send(.openSetup)
        s.send(.openPicker(.terminal))
        #expect(s.page == .pick && window.panel.frame.height == s.listHeight && window.search.shown.list.settings.count == 3 && window.search.field.placeholderAttributedString?.string == "Choose a terminal")
        key(126)
        key(36)
        #expect(s.page == .setup && s.terminal.name == "Warp" && window.search.shown.at == 2)
    }
}
