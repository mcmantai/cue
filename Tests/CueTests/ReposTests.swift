import AppKit
import Carbon
import Foundation
import Testing
@testable import CueApp
@testable import CueCore

/// Repos: finding repositories, the list of them, opening one, and choosing the folder.
@MainActor struct ReposTests {
    let b = Bench()
    var s: Launcher { b.s }

    init() {
        for path in ["/me/Code/cue/.git", "/me/Code/notes-api/.git", "/me/Code/clients/calendar-sync/.git", "/me/Code/dotfiles/.git",
                     "/me/Code/cue/inside/.git", "/me/Code/node_modules/thing/.git", "/me/Code/.hidden/thing/.git", "/me/Code/a/b/c/deep/.git", "/me/Code/plain/src"] { b.files.put(path) }
        for name in ["cue", "notes-api", "clients/calendar-sync"] {
            b.files.files["/me/Code/\(name)/.git/config"] = Data("[core]\n\tbare = false\n[remote \"origin\"]\n\turl = git@github.com:me/\(name.split(separator: "/").last!).git\n".utf8)
        }
    }

    /// Answers as macOS would.
    func answer() { s.send(.repos("/me/Code", Repos.scan("/me/Code", files: b.files))) }
    func setUp() {
        s.prefs.folder = "/me/Code"
        b.reopen()
        answer()
    }
    func enter() { b.type("repos"); b.press(.enter) }

    // MARK: Finding them

    @Test func repositoriesAreFoundButNotInsideOneAnother() throws {
        let all = try #require(Repos.scan("/me/Code", files: b.files))
        #expect(all.map(\.name) == ["calendar-sync", "cue", "dotfiles", "notes-api"])
        #expect(all.map(\.folder) == ["Code/clients", "Code", "Code", "Code"])
        #expect(all[1].page?.absoluteString == "https://github.com/me/cue" && all[2].page == nil)
        // A folder that is a repository itself, and one that can't be read.
        #expect(Repos.scan("/me/Code/cue", files: b.files)?.map(\.name) == ["cue"])
        #expect(Repos.scan("/gone", files: b.files) == nil)
    }

    @Test func aSecondWorkingTreeKnowsItsPage() {
        b.files.put("/me/Code/tree/.git")
        b.files.folders.remove("/me/Code/tree/.git")
        b.files.put("/me/Code/tree")
        let files = TreeFiles(b.files)
        #expect(Repos.scan("/me/Code/tree", files: files)?.first?.page?.absoluteString == "https://github.com/me/cue")
    }

    /// A folder whose ".git" is a file.
    private struct TreeFiles: Files {
        let files: FakeFiles
        init(_ files: FakeFiles) {
            self.files = files
            files.files["/me/Code/tree/.git"] = Data("gitdir: ../cue/.git/worktrees/tree\n".utf8)
            files.files["/me/Code/cue/.git/worktrees/tree/commondir"] = Data("../..\n".utf8)
        }
        func list(_ dir: String) -> [String]? { dir == "/me/Code/tree" ? [".git", "src"] : files.list(dir) }
        func isFolder(_ path: String) -> Bool { files.isFolder(path) }
        func exists(_ path: String) -> Bool { files.exists(path) }
        func read(_ path: String) -> Data? { files.read(path) }
        func write(_ data: Data, to path: String) -> Bool { files.write(data, to: path) }
    }

    @Test func addressesOnGitHubBecomePagesWithoutAnyKey() {
        for address in ["git@github.com:me/cue.git", "https://github.com/me/cue", "https://github.com/me/cue.git/", "ssh://git@github.com/me/cue.git", "ssh://git@github.com:22/me/cue.git",
                        "https://key@github.com/me/cue.git", "https://me:key@github.com/me/cue.git", "git@github.com-work:me/cue.git"] {
            #expect(Repos.github(address)?.absoluteString == "https://github.com/me/cue", "\(address)")
        }
        for address in ["git@gitlab.com:me/cue.git", "/me/Code/cue", "../cue", "https://github.com.evil.example/me/cue", "", "https://github.com/me"] { #expect(Repos.github(address) == nil, "\(address)") }
    }

    // MARK: The list

    @Test func reposIsFoundByItsNameAndByAnAliasOfTheUsersOwn() {
        setUp()
        for text in ["rep", "Repos"] {
            s.send(.typed(text))
            #expect(b.names.first == "Repos", "\(text)")
        }
        for text in ["proj", "projects"] {
            s.send(.typed(text))
            #expect(!b.names.contains("Repos"), "\(text)")
        }
        s.send(.typed("repos"))
        b.choose(.alias)
        b.type("w")
        b.press(.enter)
        b.reopen()
        b.type("w")
        #expect(b.names.first == "Repos")
        b.press(.enter)
        #expect(s.inside)
    }

    @Test func reposOpensAListAndEscapeGoesBackToWhereItWas() {
        setUp()
        #expect(!b.names.contains("cue") && b.names.contains("Repos"))
        enter()
        #expect(s.inside && s.query.isEmpty && b.names == ["calendar-sync", "cue", "dotfiles", "notes-api"] && s.accent != 0)
        b.type("dot")
        #expect(b.names == ["dotfiles"])
        b.press(.escape)
        #expect(s.inside && s.found.count == 4)
        b.press(.escape)
        #expect(!s.inside && s.shown && s.query == "repos" && b.names == ["Repos"])
        // Far down the list it is still selected.
        b.clear()
        while b.name(s.selected) != "Repos" { b.press(.down) }
        let offset = s.offset
        b.press(.enter)
        s.send(.back)
        #expect(b.name(s.selected) == "Repos" && s.offset == offset)
        // Cue always opens with the apps.
        b.press(.enter)
        b.reopen()
        #expect(!s.inside)
    }

    @Test func aRepoOpensWithTheChosenTool() {
        setUp()
        let open: [(Key, Mods, Int, String)] = [
            (.enter, [], 0, "VS Code /me/Code/cue"), (.enter, [], 1, "terminal /me/Code/cue"), (.enter, [], 2, "browse https://github.com/me/cue"), (.enter, [], 3, "reveal /me/Code/cue"),
            (.enter, [], 9, "reveal /me/Code/cue"), (.enter, .opt, 0, "terminal /me/Code/cue"), (.enter, .shift, 0, "browse https://github.com/me/cue"), (.enter, .cmd, 0, "reveal /me/Code/cue"),
            (.char("c"), [.cmd, .shift], 0, "copy /me/Code/cue"),
        ]
        for (key, mods, right, asked) in open {
            enter()
            b.type("cue")
            for _ in 0..<right { b.press(.right) }
            b.press(key, mods)
            #expect(!s.shown && b.mac.asked.last == asked)
            b.toggle()
        }
        // The last one opened is first, also after a restart, and Repos is a recent app.
        enter()
        #expect(b.names.first == "cue" && s.part(0) == "Recent" && s.part(1) == "All repos" && b.saved.lately == ["/me/Code/cue"] && s.prefs.recent.first == "cue:projects")
        // Another repo starts at the first tool again.
        b.press(.right)
        #expect(s.tool == 1)
        b.press(.down)
        #expect(s.tool == 0 && s.message(for: .left) == nil)
    }

    @Test func whatARepoDoesNotHaveIsNotOffered() {
        setUp()
        enter()
        b.type("dot")
        #expect(s.tools == [.editor, .terminal, .finder])
        b.press(.enter, .shift)
        #expect(s.shown && s.saying == ("dotfiles isn't on GitHub.", true))
        b.mac.editors = []
        b.reopen()
        enter()
        #expect(s.tools == [.terminal, .github, .finder] && s.actions.first == .terminal)
        b.press(.enter)
        #expect(b.mac.asked.last == "terminal /me/Code/clients/calendar-sync")
    }

    @Test func theNameOfARepoFindsItFromTheStart() {
        setUp()
        b.type("notes")
        #expect(b.names == ["Notes"])
        b.type("-")
        #expect(b.names == ["Look for “notes-” in Repos"])
        b.press(.enter)
        #expect(s.inside && s.query == "notes-" && b.names == ["notes-api"])
        b.press(.enter)
        #expect(b.mac.asked.last == "VS Code /me/Code/notes-api")
        b.toggle()
        b.type("zzz")
        #expect(b.names == ["Search Google for “zzz”"])
    }

    @Test func aRepoCanHaveAnAliasAndBeHidden() {
        setUp()
        enter()
        b.type("cal")
        b.press(.char("k"), .cmd)
        #expect(s.actions == [.open, .terminal, .github, .reveal, .copyPath, .alias, .hide] && s.title(.open, s.target!) == "Open in VS Code")
        b.press(.escape)
        b.choose(.alias)
        #expect(s.aboutAlias == "Alias for calendar-sync")
        b.type("x")
        b.press(.enter)
        #expect(s.inside && s.note == "“x” now opens calendar-sync")
        b.type("x")
        #expect(b.names == ["calendar-sync"])
        b.choose(.hide)
        b.clear()
        #expect(b.names == ["cue", "dotfiles", "notes-api"])
        b.type("calendar-sync")
        #expect(b.names == ["calendar-sync"])
    }

    @Test func reposIsAnAppThatIsOnlyInCue() {
        setUp()
        b.type("rep")
        b.press(.char("k"), .cmd)
        #expect(s.actions == [.open, .favorite, .alias, .hide] && s.menuHeight == Launcher.menuPad * 2 + Launcher.menuItem * 4 + Launcher.menuGap)
        b.press(.escape)
        let asked = b.mac.asked
        b.press(.enter, .cmd)
        b.press(.char("c"), [.cmd, .shift])
        #expect(s.shown && b.mac.asked == asked)
        b.choose(.favorite)
        b.reopen()
        #expect(b.name(0) == "Repos" && s.part(0) == "Favorites")
    }

    @Test func reposThatAreFoundLaterDoNotMoveTheSelection() {
        setUp()
        enter()
        b.press(.down)
        b.files.put("/me/Code/another/.git")
        answer()
        #expect(b.names.first == "another" && b.name(s.selected) == "cue")
        // The answer for a folder from before.
        s.send(.repos("/old", []))
        #expect(s.repos.count == 5)
    }

    // MARK: Setting it up

    @Test func theFirstTimeItAsksForAFolderAndGoesOnToTheRepos() {
        enter()
        #expect(s.page == .setup && s.settings == [.folder, .reposKeys])
        b.press(.enter)
        // Out of the way of the window that asks.
        #expect(!s.shown && b.mac.asked.last == "choose ")
        s.send(.choseFolder(nil))
        #expect(s.shown && s.page == .setup && s.prefs.folder == nil)
        b.press(.enter)
        s.send(.choseFolder("/me/Code"))
        #expect(s.inside && !s.looked && b.mac.asked.last == "find /me/Code" && b.saved.folder == "/me/Code")
        answer()
        #expect(s.found.count == 4)
        b.press(.escape)
        #expect(s.shown && !s.inside && s.page == .search)
    }

    @Test func theSettingsHaveTheFolderAndTheEditor() {
        setUp()
        b.press(.char(","), .cmd)
        s.send(.typed("git"))
        #expect(s.settings == [.repos] && s.value(.repos) == "4 repos")
        b.press(.enter)
        #expect(s.page == .setup && s.settings == [.folder, .editor, .reposKeys, .forget] && s.value(.folder) == "~/Code" && s.options(.editor) == ["VS Code", "Xcode"])
        b.press(.enter)
        s.send(.choseFolder("/me/Code"))
        #expect(s.page == .setup)
        answer()
        b.press(.down)
        b.press(.right)
        #expect(s.editor == .xcode && b.saved.editor == .xcode)
        // One that is gone from this Mac gives way to one that is there.
        b.mac.editors = [.code]
        s.findRepos()
        #expect(s.editor == .code)
        b.press(.down)
        b.press(.down)
        b.press(.enter)
        #expect(s.page == .settings && s.settings[s.chosen] == .repos && s.value(.repos) == "Off" && b.saved.folder == nil)
        b.press(.escape)
        #expect(s.page == .search && !b.names.contains("Repos"))
    }

    @Test func aFolderThatCannotBeReadIsSaidToBe() {
        s.prefs.folder = "/me/Code"
        s.send(.repos("/me/Code", nil))
        enter()
        #expect(s.lost && s.found.isEmpty && s.shown)
        b.press(.enter)
        b.press(.right)
        b.press(.char("k"), .cmd)
        #expect(s.inside && !s.menu)
        s.send(.openSetup)
        #expect(s.saying.bad && s.saying.text.contains("couldn't read"))
    }

    // MARK: Its shortcut

    let keys = Hotkey(code: 15, mods: [.opt, .cmd])
    func openSetup() {
        b.press(.char(","), .cmd)
        s.send(.openSetup)
        while s.settings[s.chosen] != .reposKeys { b.press(.down) }
    }
    func record(_ h: Hotkey) { b.press(.enter); s.send(.recorded(h)) }

    @Test func theShortcutOpensCueInReposAndPutsItAway() {
        setUp()
        openSetup()
        #expect(s.value(.reposKeys) == "None" && s.verb(.reposKeys) == "Set")
        b.press(.enter)
        // Neither works while keys are recorded, and only this line says so.
        #expect(s.recording && b.mac.bound == nil && s.value(.reposKeys) == "Press keys…" && s.value(.shortcut) == "⌥ Space")
        s.send(.recorded(keys))
        #expect(!s.recording && b.mac.reposBound == keys && b.mac.bound == Hotkey() && b.saved.reposHotkey == keys && s.value(.reposKeys) == "⌥ ⌘ K")
        // From the settings, from out of sight, and from a search.
        s.send(.toggleRepos)
        #expect(s.inside && s.page == .search && s.found.count == 4)
        s.send(.toggleRepos)
        #expect(!s.shown)
        s.send(.toggleRepos)
        #expect(s.shown && s.inside && s.query.isEmpty)
        b.press(.escape)
        #expect(s.shown && !s.inside)
        b.type("saf")
        s.send(.toggleRepos)
        #expect(s.inside && s.query.isEmpty)
        b.press(.escape)
        #expect(s.query == "saf" && b.names == ["Safari"])
        // The one of Cue still opens the apps.
        b.reopen()
        #expect(!s.inside)
        // After a restart it is there again.
        let mac = FakeMac()
        Launcher(home: "/me", version: "0.0.7", dev: false, mac: mac, files: b.files).start(atLogin: true)
        #expect(mac.reposBound == keys)
    }

    @Test func aShortcutNeedsAFolderFirst() {
        for way in ["the list", "the settings"] {
            if way == "the list" { enter(); b.press(.down) } else { b.reopen(); openSetup() }
            #expect(s.settings[s.chosen] == .reposKeys && s.value(.reposKeys) == "Needs a folder" && s.verb(.reposKeys) == "Choose folder")
            b.press(.enter)
            #expect(!s.recording && !s.shown && b.mac.asked.last == "choose ")
            // No folder, no shortcut.
            s.send(.recorded(keys))
            s.send(.choseFolder(nil))
            #expect(s.shown && s.page == .setup && s.settings[s.chosen] == .reposKeys && !s.recording && s.prefs.reposHotkey == nil)
            b.press(.enter)
            s.send(.choseFolder("/me/Code"))
            #expect(s.page == .setup && s.recording && s.settings[s.chosen] == .reposKeys, "\(way)")
            s.send(.recorded(keys))
            #expect(b.mac.reposBound == keys)
            // Turning Repos off takes the shortcut along.
            s.send(.forgetFolder)
            #expect(b.mac.reposBound == nil && b.saved.reposHotkey == nil && s.reposKeys.isEmpty)
            s.setHidden(App.repos.path, false)
            b.reopen()
        }
        // One without a folder in the settings file does nothing.
        s.prefs.reposHotkey = keys
        b.reopen()
        #expect(b.mac.reposBound == nil)
        // Choosing only a folder goes on to the repos, as before.
        enter()
        b.press(.enter)
        s.send(.choseFolder("/me/Code"))
        #expect(s.inside && !s.recording)
    }

    @Test func aShortcutThatIsInUseIsNotTaken() {
        setUp()
        openSetup()
        record(Hotkey())
        #expect(s.saying == ("That shortcut already opens Cue. Pick a different one.", true) && s.prefs.reposHotkey == nil && b.mac.bound == Hotkey())
        record(Hotkey(code: 49, mods: .cmd))
        #expect(s.saying.text.hasPrefix("macOS already uses") && s.prefs.reposHotkey == nil)
        record(Hotkey(code: 6, mods: [.ctrl, .opt]))
        #expect(s.saying.text.hasPrefix("Another app") && s.prefs.reposHotkey == nil && b.mac.reposBound == nil)
        record(keys)
        #expect(s.saying.text.isEmpty && b.mac.reposBound == keys)
        // The old one stays when the new one is refused, or with Esc.
        record(Hotkey(code: 6, mods: [.ctrl, .opt]))
        #expect(s.page == .setup && s.prefs.reposHotkey == keys && b.mac.reposBound == keys)
        b.press(.enter)
        s.send(.recordCancelled)
        #expect(b.mac.reposBound == keys)
        // Neither can Cue's own be this one.
        s.send(.back)
        s.send(.record)
        s.send(.recorded(keys))
        #expect(s.saying.text.hasPrefix("That shortcut already opens Repos") && b.mac.bound == Hotkey())
        // Delete takes it away, though not Cue's own.
        s.send(.record)
        s.send(.recorded(.delete))
        #expect(s.recording && s.prefs.hotkey == Hotkey())
        s.send(.recordCancelled)
        openSetup()
        record(.delete)
        #expect(!s.recording && b.mac.reposBound == nil && b.saved.reposHotkey == nil && s.value(.reposKeys) == "None")
    }

    @Test func aSavedShortcutThatIsRefusedIsOnlySaidWhereItCanBeChanged() {
        setUp()
        s.prefs.reposHotkey = Hotkey(code: 6, mods: [.ctrl, .opt])
        b.reopen()
        #expect(s.page == .search && s.saying.text.isEmpty && b.mac.bound == Hotkey())
        openSetup()
        #expect(s.saying.text.hasPrefix("Another app"))
        record(keys)
        #expect(s.saying.text.isEmpty && b.mac.reposBound == keys)
    }

    /// As macOS tells about them. Each only answers to its own.
    @Test func theTwoShortcutsAreToldApart() {
        var heard: [Opens] = []
        let all = [Opens.cue, .repos].map { o in Shortcut(o) { heard.append(o) } }
        for o in [Opens.cue, .repos, .cue] {
            var event: EventRef?, id = EventHotKeyID(signature: 0x43756521, id: o.rawValue)
            CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &event)
            SetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &id)
            #expect(SendEventToEventTarget(event, GetApplicationEventTarget()) == noErr)
        }
        #expect(heard == [.cue, .repos, .cue])
        // The handlers stay as long as Cue does.
        all.forEach { _ = Unmanaged.passRetained($0) }
    }

    @Test func reposHasAnIconWithAColour() {
        #expect(iconColor(icon(of: App.repos.path)) != 0)
        #expect(iconColor(folderIcon(0x41a1e2)) != 0)
    }
}
