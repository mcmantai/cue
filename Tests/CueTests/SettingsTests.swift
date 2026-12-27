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
