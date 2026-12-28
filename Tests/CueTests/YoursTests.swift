import CoreGraphics
import Foundation
import Testing
@testable import CueCore

/// Favorites, hidden apps and aliases.
@MainActor struct YoursTests {
    let b = Bench()
    var s: Launcher { b.s }

    @Test func favoritesComeFirstInTheOrderTheyWereAdded() {
        for q in ["safari", "mail"] { b.open(q) }
        // Mail, Safari, then the rest.
        b.press(.down)
        b.choose(.favorite)
        #expect(s.shown && !s.menu && s.note == "Added to Favorites")
        #expect(s.favorites == 1 && s.recent == 1 && s.found.count == 11)
        #expect(b.names.prefix(2) == ["Safari", "Mail"] && s.selected == 0)
        #expect([0, 1, 2].map(s.part) == ["Favorites", "Recent", "All apps"])
        b.type("notes")
        #expect(s.note.isEmpty)
        b.choose(.favorite)
        b.reopen()
        #expect(s.favorites == 2 && b.names.prefix(2) == ["Safari", "Notes"])
        #expect(b.saved.favorites == ["/Applications/Safari.app", "/Applications/Notes.app"])
        b.choose(.favorite)
        #expect(s.favorites == 1 && s.note == "Removed from Favorites")
        // Back among the recent apps, still selected.
        #expect(b.name(s.selected) == "Safari" && s.selected == 2)
    }

    @Test func favoritesMoveUpAndDownAmongThemselves() {
        // One that is gone isn't shown, and keeps its place.
        s.prefs.favorites = ["Safari", "Gone", "Mail", "Notes"].map { "/Applications/\($0).app" }
        s.prefs.recent = ["/Applications/Maps.app"]
        s.refilter()
        b.press(.down, .opt)
        #expect(b.names.prefix(4) == ["Mail", "Safari", "Notes", "Maps"] && s.selected == 1)
        #expect(b.saved.favorites == ["Mail", "Gone", "Safari", "Notes"].map { "/Applications/\($0).app" })
        // It stops at the last favorite, and at the first.
        b.press(.down, .opt)
        b.press(.down, .opt)
        #expect(b.names.prefix(4) == ["Mail", "Notes", "Safari", "Maps"] && s.selected == 2)
        for _ in 0..<3 { b.press(.up, .opt) }
        #expect(b.name(0) == "Safari" && s.selected == 0)
        b.reopen()
        #expect(b.names.prefix(4) == ["Safari", "Mail", "Notes", "Maps"])
        // Other apps stay where they are, and so do favorites in a search.
        for _ in 0..<3 { b.press(.down) }
        #expect(s.message(for: .up, .opt) == nil)
        b.type("mail")
        #expect(s.message(for: .down, .opt) == nil)
        b.clear()
        b.files.full = true
        b.press(.down, .opt)
        #expect(!s.launchProblem.isEmpty)
    }

    @Test func openingFavoritesLeavesRoomForFiveRecentApps() {
        b.type("safari")
        b.choose(.favorite)
        b.reopen()
        for q in ["notes", "music", "photos", "preview", "terminal", "maps", "safari"] { b.open(q) }
        #expect(s.favorites == 1 && s.recent == 5 && b.name(1) == "Maps" && b.name(5) == "Music")
        // The line above "All apps" is in sight too, and a part of the first app below it.
        #expect(s.listHeight <= Launcher.height - Launcher.said && s.view == s.above(s.found.indices.last { s.above($0 + 1) <= s.view }! + 2) - Launcher.row + Launcher.peek)
    }

    @Test func withThreePartsTheListScrollsToItsEndAndBack() {
        s.prefs.favorites = ["/Applications/Safari.app", "/Applications/Gone.app"]
        s.prefs.recent = ["/Applications/Mail.app"]
        s.refilter()
        #expect(s.favorites == 1 && s.recent == 1)
        b.press(.up)
        #expect(s.selected == 10 && s.offset == s.above(11) + Launcher.foot - s.view && !s.more.below)
        b.press(.down)
        #expect(s.offset == 0)
        // The rows, one after another, are where the list says they are.
        #expect((0..<11).reduce(0) { $0 + s.rowHeight($1) } == s.above(11))
        #expect((0..<2).reduce(0) { $0 + s.rowHeight($1) } == s.above(2))
    }

    @Test func aHiddenAppIsOnlyFoundByItsFullNameWhereItCanBeBroughtBack() {
        b.type("mail")
        b.choose(.favorite)
        b.choose(.hide)
        #expect(s.shown && s.note == "Mail is hidden. You can bring it back in Settings." && s.prefs.favorites.isEmpty)
        b.clear()
        #expect(s.found.count == 10 && s.favorites == 0)
        b.type("mai")
        #expect(s.target == nil)
        b.type("l")
        #expect(b.name(0) == "Mail")
        b.press(.char("k"), .cmd)
        #expect(s.actions == [.open, .reveal, .copyPath, .alias, .hide, .quit])
        b.press(.escape)
        b.choose(.hide)
        #expect(s.note == "Mail is back in the list")
        b.reopen()
        #expect(s.found.count == 11 && b.saved.hidden.isEmpty)
    }

    // MARK: The page with your apps

    /// What is on it, with the parts it is in.
    var mine: [String] { s.yours.map { ($0.part.isEmpty ? "" : $0.part + ": ") + s.apps[$0.app].name } }
    func openYours() { b.press(.char(","), .cmd); s.send(.openYours) }

    @Test func yourAppsAreEachThereOnceAndDeletedOnesAreNot() {
        s.prefs.favorites = ["Safari", "Gone", "Mail"].map { "/Applications/\($0).app" }
        s.prefs.aliases = [Alias(name: "m", path: "/Applications/Mail.app"), Alias(name: "cal", path: "/Applications/Calendar.app"), Alias(name: "n", path: "/Applications/Notes.app")]
        s.prefs.hidden = ["/Applications/Notes.app", "/Applications/Gone.app"]
        b.press(.char(","), .cmd)
        #expect(s.value(.yours) == "4 apps")
        openYours()
        #expect(mine == ["Favorites: Safari", "Mail", "With an alias: Calendar", "Hidden: Notes"])
        b.press(.down)
        #expect(s.owned == 1 && s.accent == 0x3399ff)
        b.press(.up)
        b.press(.up)
        #expect(s.owned == 3)
        // Favorites change places, past the one that is gone.
        b.press(.down)
        b.press(.down, .opt)
        b.press(.down, .opt)
        #expect(s.owned == 1 && b.saved.favorites == ["Mail", "Gone", "Safari"].map { "/Applications/\($0).app" })
    }

    @Test func returnUsesTheControlThatTheArrowsChose() {
        s.prefs.favorites = ["/Applications/Mail.app"]
        s.refilter()
        openYours()
        #expect(s.control == .favorite)
        b.press(.left)
        #expect(s.control == .favorite)
        // Taken out, it stays to be put back.
        b.press(.enter)
        #expect(mine == ["Just taken out: Mail"] && b.saved.favorites.isEmpty)
        b.press(.enter)
        #expect(mine == ["Favorites: Mail"] && b.saved.favorites.count == 1)
        for _ in 0..<4 { b.press(.right) }
        #expect(s.control == .hide)
        b.press(.enter)
        #expect(mine == ["Hidden: Mail"] && b.saved.favorites.isEmpty && b.saved.hidden.count == 1)
        // A favorite isn't hidden.
        s.send(.use(0, .favorite))
        #expect(mine == ["Favorites: Mail"] && b.saved.hidden.isEmpty && s.control == .favorite)
        s.send(.use(9, .hide))
        #expect(b.saved.hidden.isEmpty)
        b.press(.escape)
        b.press(.escape)
        #expect(s.page == .search && s.favorites == 1 && b.name(0) == "Mail")
    }

    @Test func anyAppIsFoundAmongYourAppsByTyping() {
        s.prefs.hidden = ["/Applications/Maps.app"]
        s.prefs.aliases = [Alias(name: "ma", path: "/Applications/Terminal.app")]
        openYours()
        s.send(.typed("ma"))
        #expect(mine == ["Terminal", "Mail", "Maps"] && s.owned == 0)
        b.press(.down)
        b.press(.enter)
        #expect(b.saved.favorites == ["/Applications/Mail.app"] && mine == ["Terminal", "Mail", "Maps"] && s.owned == 1)
        s.send(.typed("zzz"))
        b.press(.down)
        b.press(.enter)
        #expect(mine.isEmpty && s.listHeight == Launcher.top + Launcher.row + Launcher.foot)
        // What was typed goes first.
        b.press(.escape)
        #expect(s.page == .yours && s.filter.isEmpty)
        b.press(.escape)
        #expect(s.page == .settings)
    }

    @Test func anAliasIsTypedOnTheRowOfItsApp() {
        s.prefs.aliases = [Alias(name: "x", path: "/Applications/Mail.app")]
        openYours()
        s.send(.typed("notes"))
        b.press(.right)
        b.press(.enter)
        #expect(s.naming == "/Applications/Notes.app" && mine == ["Notes"])
        // The pointer leaves it alone.
        s.send(.point(0, .zero))
        s.send(.point(0, CGPoint(x: 1, y: 1)))
        b.type("X")
        b.press(.enter)
        #expect(!s.naming.isEmpty && s.saying == ("“X” already opens Mail.", true))
        b.backspace()
        b.type("nn")
        b.press(.enter)
        #expect(s.naming.isEmpty && s.saying.text.isEmpty && s.filter == "notes" && s.alias("/Applications/Notes.app") == "nn")
        b.press(.enter)
        b.type("q")
        b.press(.escape)
        #expect(s.page == .yours && s.naming.isEmpty && s.alias("/Applications/Notes.app") == "nn")
        b.press(.escape)
        #expect(mine == ["With an alias: Mail", "Notes"] && s.owned == 1)
        // Going away in the middle of it changes nothing.
        b.press(.enter)
        b.type("q")
        b.reopen()
        #expect(s.page == .search && s.naming.isEmpty && s.alias("/Applications/Notes.app") == "nn")
    }

    @Test func aLongListOfYourAppsScrollsWithTheSelection() {
        s.prefs.favorites = s.apps.map(\.path)
        openYours()
        #expect(s.listHeight <= Launcher.height - Launcher.said && s.listHeight > Launcher.top + Launcher.row * 7 && s.more == (false, true))
        b.press(.up)
        #expect(s.owned == 10 && s.more == (true, false))
        b.press(.down)
        #expect(s.owned == 0 && s.more == (false, true))
        s.send(.scrolled(9999))
        #expect(!s.more.below)
    }

    @Test func anAliasPutsItsAppFirstAlsoWhenTheAppIsHidden() {
        b.type("terminal")
        b.choose(.alias)
        #expect(s.shown && s.naming == "/Applications/Terminal.app" && s.found.count == 1)
        b.type(" Ma ")
        #expect(s.draft == " Ma " && s.query == "terminal")
        b.press(.enter)
        #expect(s.naming.isEmpty && s.query.isEmpty && s.note == "“Ma” now opens Terminal" && b.name(s.selected) == "Terminal")
        b.type("ma")
        #expect(b.names.prefix(2) == ["Terminal", "Mail"])
        // Half of it finds the app too, after the names that start that way.
        b.backspace()
        #expect(b.name(0) == "Mail" && b.name(3) == "Terminal")
        b.type("a")
        b.choose(.hide)
        b.clear()
        b.type("ma")
        #expect(b.name(0) == "Terminal")
        #expect(b.saved.aliases == [Alias(name: "Ma", path: "/Applications/Terminal.app")])
    }

    @Test func anAppShowsUpWhileItsAliasIsTypedBelowNamesThatStartThatWay() {
        s.prefs.aliases = [Alias(name: "Téxt", path: "/Applications/Mail.app"), Alias(name: "pho", path: "/Applications/Photos.app")]
        b.type("te")
        // Above Notes, which only has the letters in the middle.
        #expect(b.names == ["Terminal", "Mail", "Notes"])
        b.type("xt")
        #expect(b.names == ["Mail"])
        // More than the alias is something else.
        b.type("s")
        #expect(s.target == nil)
        // Found by its name and its alias, it is there once.
        b.clear()
        b.type("ph")
        #expect(s.found.count == 1)
        // A hidden app needs the whole alias.
        b.clear()
        s.prefs.hidden = ["/Applications/Mail.app"]
        b.type("tex")
        #expect(s.target == nil)
        b.type("t")
        #expect(b.name(0) == "Mail")
    }

    @Test func anAliasBelongsToOneAppAndSavingNothingTakesItAway() {
        s.prefs.aliases = [Alias(name: "x", path: "/Applications/Mail.app"), Alias(name: "y", path: "/Applications/Gone.app")]
        b.type("notes")
        b.choose(.alias)
        b.type("X")
        b.press(.enter)
        #expect(!s.naming.isEmpty && s.launchProblem == "“X” already opens Mail.")
        b.backspace()
        #expect(s.launchProblem.isEmpty)
        // The app that had this one is gone.
        b.type("y")
        b.press(.enter)
        #expect(s.alias("/Applications/Notes.app") == "y" && s.prefs.aliases.count == 2)
        b.choose(.alias)
        #expect(s.draft == "y")
        b.backspace()
        b.press(.enter)
        #expect(s.note == "Alias removed" && s.alias("/Applications/Notes.app").isEmpty)
        b.choose(.alias)
        b.type("abcdefghijklmnopqrstu")
        b.press(.enter)
        #expect(s.launchProblem == "An alias can have up to 20 characters.")
    }

    @Test func escapeLeavesTheAliasAsItWasAndHidingCueDoesToo() {
        b.type("notes")
        b.choose(.alias)
        b.type("n")
        b.press(.escape)
        #expect(s.shown && s.naming.isEmpty && s.query == "notes" && s.prefs.aliases.isEmpty)
        b.choose(.alias)
        // An update that turns up meanwhile changes nothing here.
        s.send(.updateChecked(version: "9.0.0", notes: ""))
        b.type("n")
        #expect(s.draft == "n" && b.name(0) == "Notes")
        b.reopen()
        #expect(s.shown && s.naming.isEmpty && s.query.isEmpty && s.prefs.aliases.isEmpty)
    }
}
