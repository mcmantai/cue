import AppKit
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
    func enter() { b.type("proj"); b.press(.enter) }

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

    @Test func reposIsFoundByBothItsNames() {
        for text in ["rep", "repos", "proj"] {
            s.send(.typed(text))
            #expect(b.names.first == "Repos", "\(text)")
        }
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
        #expect(!s.inside && s.shown && s.query == "proj" && b.names == ["Repos"])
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
        b.type("proj")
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
        #expect(s.page == .setup && s.settings == [.folder])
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
        #expect(s.page == .setup && s.settings == [.folder, .editor, .forget] && s.value(.folder) == "~/Code" && s.options(.editor) == ["VS Code", "Xcode"])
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

    // MARK: The window

    @Test func theWindowShowsTheReposAndTheirTools() throws {
        _ = NSApplication.shared
        b.mac.still = true
        s.still = true
        setUp()
        let window = Window(s)
        s.changed = { [window] in window.draw() }
        window.draw()
        enter()
        #expect(window.panel.frame.height == s.listHeight && window.search.shown.list.inside)
        func all(_ v: NSView) -> [NSView] { [v] + v.subviews.flatMap(all) }
        let tools = try #require(all(window.panel.contentView!).compactMap { $0 as? Tools }.first { !$0.isHiddenOrHasHiddenAncestor })
        #expect(tools.subviews.count == 4 && tools.frame.maxX == tools.superview!.bounds.width - 5)
        // The arrow is for the text until the caret is at its end.
        b.type("cue")
        window.search.field.currentEditor()?.selectedRange = NSRange(location: 1, length: 0)
        #expect(!window.search.atEnd)
        window.search.field.currentEditor()?.selectedRange = NSRange(location: 3, length: 0)
        #expect(window.search.atEnd)
        // Clicking a tool opens the repo with it.
        let now = try #require(all(window.panel.contentView!).compactMap { $0 as? Tools }.first { !$0.isHiddenOrHasHiddenAncestor })
        #expect((now.subviews[1] as? Press)?.accessibilityPerformPress() == true && b.mac.asked.last == "terminal /me/Code/cue")
    }

    @Test func reposHasAnIconWithAColour() {
        #expect(iconColor(icon(of: App.repos.path)) != 0)
        #expect(iconColor(folderIcon(0x41a1e2)) != 0)
    }
}
