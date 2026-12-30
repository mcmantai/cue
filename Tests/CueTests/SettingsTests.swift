import Foundation
import Testing
@testable import CueCore

/// The settings page, and the file the settings are kept in.
@MainActor struct SettingsTests {
    let b = Bench()
    var s: Launcher { b.s }

    @Test func settingsAreChangedByHandAndRemembered() {
        b.press(.char(","), .cmd)
        #expect(s.page == .settings && s.shown && s.dark)
        s.send(.theme(.light))
        #expect(s.prefs.theme == .light && !s.dark)
        s.send(.record)
        // No shortcut while recording, so that the old one can be recorded.
        #expect(s.recording && b.mac.bound == nil)
        s.send(.recorded(Hotkey(code: 40, mods: [.opt, .ctrl])))
        #expect(!s.recording && s.hotkeyProblem.isEmpty && s.keys == ["⌃", "⌥", "K"])
        #expect(b.mac.bound == s.prefs.hotkey && b.saved == s.prefs)
    }

    @Test func aShortcutThatCannotBeUsedIsRefusedAndTheOldOneStays() {
        b.press(.char(","), .cmd)
        s.send(.record)
        s.send(.recorded(Hotkey(code: 40, mods: .shift)))
        #expect(s.recording && s.hotkeyProblem == "Hold ⌘, ⌥ or ⌃ with a key.")
        s.send(.recorded(Hotkey(code: 49, mods: .cmd)))
        #expect(!s.recording && s.hotkeyProblem.hasPrefix("macOS already uses") && b.mac.bound == Hotkey())
        s.send(.record)
        s.send(.recorded(Hotkey(code: 6, mods: [.ctrl, .opt])))
        #expect(s.hotkeyProblem.hasPrefix("Another app") && s.page == .settings)
        #expect(b.mac.bound == Hotkey() && s.prefs.hotkey == Hotkey() && b.saved.hotkey == Hotkey())
    }

    @Test func theSettingsAreChangedWithTheArrowsAndReturn() {
        b.press(.char(","), .cmd)
        func now() -> Setting { s.settings[s.chosen] }
        #expect(now() == .shortcut && s.value(.shortcut) == "⌥ Space")
        b.press(.enter)
        #expect(s.recording && s.value(.shortcut) == "Press keys…")
        // A click elsewhere only ends that.
        s.send(.press(1))
        #expect(!s.recording && now() == .appearance && s.value(.appearance).isEmpty && s.note(.appearance) == "How Cue looks")
        b.press(.right)
        #expect(s.prefs.theme == .system)
        b.press(.enter)
        #expect(s.page == .appearance && s.settings == [.theme, .coloring, .glow, .background] && now() == .theme)
        b.press(.left)
        #expect(s.prefs.theme == .system)
        b.press(.right)
        #expect(s.prefs.theme == .light && b.saved.theme == .light)
        b.press(.enter)
        b.press(.enter)
        #expect(s.prefs.theme == .system)
        b.press(.escape)
        #expect(s.page == .settings && now() == .appearance)
        b.press(.tab)
        b.press(.right)
        #expect(now() == .login && s.login == .on)
        b.press(.right)
        #expect(s.login == .on)
        b.press(.down)
        s.send(.choose(3))
        #expect(now() == .web && s.engine == .off)
        b.press(.down)
        b.press(.enter)
        #expect(s.page == .yours)
        b.press(.escape)
        #expect(s.page == .settings && now() == .yours)
        b.press(.down)
        #expect(now() == .repos && s.value(.repos) == "Off")
        b.press(.down)
        b.press(.left)
        #expect(now() == .updates && !s.prefs.updates && s.value(.updates) == "Off")
        b.press(.enter)
        #expect(s.work == .checking)
        s.send(.updateChecked(version: "0.0.7", notes: ""))
        #expect(s.note(.updates) == "Cue is up to date")
        b.press(.down)
        b.press(.down)
        b.press(.enter)
        #expect(now() == .quit && b.mac.asked.last == "quit Cue")
        b.press(.down)
        b.press(.up)
        #expect(now() == .quit)
        #expect(s.listHeight <= Launcher.height + Launcher.foot)
    }

    @Test func cueHasTheColorOfTheAppOrOneOfItsOwnOrNone() {
        b.type("mail")
        #expect(s.accent == 0x3399ff && s.glows && !s.opaque)
        b.press(.char(","), .cmd)
        s.send(.openAppearance)
        func now() -> Setting { s.settings[s.chosen] }
        b.press(.down)
        b.press(.right)
        #expect(now() == .coloring && s.coloring == .one && s.settings == [.theme, .coloring, .swatch, .glow, .background])
        // That of the Mac, until another is chosen.
        #expect(s.swatch == .mac && s.accent == b.mac.accent)
        b.press(.down)
        b.press(.right)
        #expect(now() == .swatch && s.note(.swatch) == "Red" && s.accent == 0xff7a70 && b.saved.swatch == .red)
        b.press(.down)
        b.press(.left)
        // Without the glow the colour stays.
        #expect(now() == .glow && !s.glows && s.accent == 0xff7a70 && b.saved.glow == false)
        b.press(.down)
        b.press(.enter)
        #expect(now() == .background && s.opaque && b.saved.solid == true)
        b.press(.enter)
        #expect(!s.opaque)
        s.send(.coloring(.none))
        #expect(s.accent == 0 && s.settings == [.theme, .coloring, .background] && b.saved.coloring == Coloring.none)
        b.reopen()
        b.type("mail")
        #expect(s.accent == 0)
        s.send(.coloring(.app))
        #expect(s.accent == 0x3399ff)
    }

    @Test func cueStaysSolidWhereTheMacHasLessTransparency() {
        b.mac.opaque = true
        b.reopen()
        s.send(.openAppearance)
        #expect(s.opaque && s.value(.background) == "Solid" && s.options(.background).isEmpty && !s.note(.background).isEmpty)
        s.send(.solid(false))
        #expect(s.opaque)
    }

    @Test func settingsAreFoundByWhatTheyCanBe() {
        b.press(.char(","), .cmd)
        for (text, found) in [("goo", [Setting.web]), ("dark", [.appearance]), ("theme", [.appearance]), ("glow", [.appearance]), ("hidden", [.yours]), ("quit", [.quit]), ("zzz", [])] {
            s.send(.typed(text))
            #expect(s.settings == found)
        }
        for k in [Key.enter, .down, .right] { b.press(k) }
        #expect(s.page == .settings && s.query.isEmpty)
        b.press(.escape)
        #expect(s.page == .settings && s.settings.count == 9)
    }

    @Test func opensAtLoginOnlyOnceMacOSWasTold() {
        b.mac.login = .needsApproval
        b.press(.char(","), .cmd)
        #expect(s.saying.text.hasPrefix("Allow Cue") && s.verb(.login) == "Open Login Items" && s.option(.login) == 1)
        b.mac.login = .unavailable
        b.press(.escape)
        b.press(.char(","), .cmd)
        #expect(s.options(.login).isEmpty && s.value(.login) == "Not available")
        b.press(.down)
        b.press(.down)
        b.press(.enter)
        b.press(.right)
        #expect(s.login == .unavailable)
    }

    @Test func escapeGoesBackFromTheSettingsToTheSearch() {
        b.press(.char(","), .cmd)
        b.press(.escape)
        #expect(s.page == .search && s.shown)
        b.type("saf")
        #expect(b.name(0) == "Safari")
    }

    @Test func theShortcutPutsTheSettingsAwayAndComesBackToTheSearch() {
        b.press(.char(","), .cmd)
        s.send(.record)
        b.toggle()
        #expect(!s.shown && !s.recording)
        b.toggle()
        #expect(s.shown && s.page == .search)
    }

    @Test func settingsThatCannotBeSavedAreSaidToBe() {
        b.files.full = true
        s.send(.theme(.dark))
        #expect(s.saveProblem.hasPrefix("Couldn't save"))
        b.files.full = false
        s.send(.theme(.dark))
        #expect(s.saveProblem.isEmpty)
    }

    @Test func aSettingsFileThatCannotBeReadIsKeptAside() {
        let files = FakeFiles()
        files.files["\(folder)/settings.json"] = Data("{oops".utf8)
        #expect(Prefs.load(home: "/me", files: files) == Prefs())
        #expect(files.text("\(folder)/settings.unreadable.json") == "{oops")
    }

    @Test func aShortcutNeedsAModifierUnlessItIsAFunctionKey() {
        #expect(!Hotkey(code: 0, mods: []).usable)
        #expect(!Hotkey(code: 0, mods: .shift).usable)
        #expect(Hotkey(code: 96, mods: []).usable)
        #expect(Hotkey().pieces(typed: "") == ["⌥", "Space"])
    }

    @Test func settingsSavedByEarlierVersionsStillLoad() {
        let files = FakeFiles()
        files.files["\(folder)/settings.json"] = Data(#"{"hotkey":{"code":40,"mods":12},"theme":"Light"}"#.utf8)
        var p = Prefs.load(home: "/me", files: files)
        #expect(p.hotkey == Hotkey(code: 40, mods: [.opt, .ctrl]) && p.theme == .light && p.updates && p.skipped == "")
        files.files["\(folder)/settings.json"] = Data(#"{"hotkey":{"code":40,"mods":12},"theme":"Dark","updates":false,"skipped":"0.0.4","recent":["/Applications/Mail.app"]}"#.utf8)
        p = Prefs.load(home: "/me", files: files)
        #expect(p.theme == .dark && !p.updates && p.skipped == "0.0.4" && p.recent == ["/Applications/Mail.app"])
        #expect(p.favorites.isEmpty && p.hidden.isEmpty && p.aliases.isEmpty)
    }

    /// So that going back to a version written in Blood loses nothing.
    @Test func settingsAreSavedAsEarlierVersionsWroteThem() {
        let files = FakeFiles()
        var p = Prefs()
        p.aliases = [Alias(name: "x", path: "/a.app")]
        #expect(p.save(home: "/me", files: files))
        #expect(files.text("\(folder)/settings.json") == #"{"aliases":[{"name":"x","path":"/a.app"}],"favorites":[],"hidden":[],"hotkey":{"code":49,"mods":4},"recent":[],"skipped":"","theme":"System","updates":true}"#)
    }

    @Test func theSearchEngineIsChosenAndRemembered() {
        #expect(s.engine == .google && b.saved.engine == nil)
        s.send(.engine(.duck))
        #expect(s.engine == .duck && b.saved.engine == .duck)
    }

    @Test func cueDevKeepsItsOwnSettingsAndShortcut() {
        let files = FakeFiles()
        var p = Prefs.load(home: "/me", dev: true, files: files)
        #expect(p.hotkey.pieces(typed: "") == ["⌃", "⌥", "Space"])
        p.theme = .dark
        #expect(p.save(home: "/me", dev: true, files: files))
        #expect(Prefs.load(home: "/me", dev: true, files: files).theme == .dark)
        #expect(Prefs.load(home: "/me", files: files) == Prefs())
    }
}
