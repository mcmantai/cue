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
        // Mail, then Safari.
        b.press(.right)
        b.choose(.favorite)
        #expect(s.shown && !s.menu && s.note == "Added to Favorites")
        #expect(s.favorites == 1 && b.names == ["Safari", "Mail"] && s.selected == 0)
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

    @Test func favoritesMoveAlongTheRowAmongThemselves() {
        // One that is gone isn't shown, and keeps its place.
        s.prefs.favorites = ["Safari", "Gone", "Mail", "Notes"].map { "/Applications/\($0).app" }
        s.prefs.recent = ["/Applications/Maps.app"]
        s.refilter()
        b.press(.right, .opt)
        #expect(b.names.prefix(4) == ["Mail", "Safari", "Notes", "Maps"] && s.selected == 1)
        #expect(b.saved.favorites == ["Mail", "Gone", "Safari", "Notes"].map { "/Applications/\($0).app" })
        // It stops at the last favorite, and at the first.
        b.press(.right, .opt)
        b.press(.right, .opt)
        #expect(b.names.prefix(4) == ["Mail", "Notes", "Safari", "Maps"] && s.selected == 2)
        for _ in 0..<3 { b.press(.left, .opt) }
        #expect(b.name(0) == "Safari" && s.selected == 0)
        b.reopen()
        #expect(b.names.prefix(4) == ["Safari", "Mail", "Notes", "Maps"])
        // Other apps stay where they are, and so do favorites in a search.
        for _ in 0..<3 { b.press(.right) }
        #expect(s.message(for: .left, .opt) == nil)
        b.type("mail")
        #expect(s.message(for: .down, .opt) == nil)
        b.clear()
        b.files.full = true
        b.press(.right, .opt)
        #expect(!s.launchProblem.isEmpty)
    }

    @Test func openingFavoritesDoesNotTakeThePlaceOfRecentApps() {
        b.type("safari")
        b.choose(.favorite)
        b.reopen()
        for q in ["notes", "music", "photos", "preview", "terminal", "maps", "safari"] { b.open(q) }
        #expect(s.favorites == 1 && b.names == ["Safari", "Maps", "Terminal", "Preview", "Photos", "Music", "Notes", "Mail"])
    }

    @Test func moreFavoritesThanTheRowHoldsAreAboveAllApps() {
        let names = ["Safari", "Notes", "Maps", "Music", "Photos", "Preview", "Gone"]
        s.prefs.favorites = names.map { "/Applications/\($0).app" }
        s.prefs.recent = ["/Applications/Calendar.app"]
        s.refilter()
        #expect(s.favorites == 6 && s.found.count == 8 && b.name(6) == "Calendar" && b.name(7) == "Mail")
        // The list starts with them too, and with the app opened last.
        b.all()
        #expect(s.favorites == 6 && s.found.count == 11 && b.name(6) == "Calendar" && s.part(6) == "Recent" && b.name(7) == "IDLE")
        b.press(.escape)
        b.type("terminal")
        b.choose(.favorite)
        #expect(s.note.contains("under All apps"))
        b.clear()
        #expect(s.favorites == 6 && !b.names.contains("Terminal"))
        b.all()
        #expect(s.favorites == 7 && s.found.count == 11 && b.name(6) == "Terminal")
        #expect((0..<11).filter(s.headed) == [0, 7, 8] && [0, 7, 8].map(s.part) == ["Favorites", "Recent", "All apps"])
        // They change places there too, so that it can get into the row.
        for _ in 0..<6 { b.press(.down) }
        b.press(.up, .opt)
        #expect(b.name(5) == "Terminal" && s.selected == 5)
        // To the last app and back, and the line above the first is in sight again.
        for _ in 0..<5 { b.press(.down) }
        #expect(s.selected == 10 && s.offset == Launcher.row * 11 + Launcher.head * 3 - Launcher.row * 8)
        b.press(.down)
        #expect(s.selected == 0 && s.offset == 0)
    }

    @Test func theListHasFavoritesAndTheLastFiveAppsAboveAllApps() {
        // Nothing to put above them yet, so there are no lines either.
        b.all()
        #expect(s.found.count == 11 && b.name(0) == "Calendar" && !(0..<11).contains(where: s.headed))
        b.press(.escape)
        s.prefs.favorites = ["/Applications/Safari.app"]
        s.prefs.recent = ["Safari", "Mail", "Gone", "Notes", "Maps", "Music", "Photos", "Preview"].map { "/Applications/\($0).app" }
        s.prefs.hidden = ["/Applications/Notes.app"]
        b.all()
        #expect(b.names.prefix(7) == ["Safari", "Mail", "Maps", "Music", "Photos", "Preview", "Calendar"] && s.found.count == 10)
        #expect((0..<10).filter(s.headed) == [0, 1, 6] && [0, 1, 6].map(s.part) == ["Favorites", "Recent", "All apps"])
        // A search is ordered by how well it matches, without lines.
        b.type("ma")
        #expect(b.names.prefix(2) == ["Mail", "Maps"] && !s.headed(0))
    }

    @Test func aHiddenAppIsOnlyFoundByItsFullNameWhereItCanBeBroughtBack() {
        b.type("mail")
        b.choose(.favorite)
        b.choose(.hide)
        #expect(s.shown && s.note == "Mail is hidden. You can bring it back in Settings." && s.prefs.favorites.isEmpty)
        b.clear()
        #expect(s.favorites == 0 && !b.names.contains("Mail"))
        b.all()
        #expect(s.found.count == 10)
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
        b.all()
        #expect(s.found.count == 11 && b.saved.hidden.isEmpty)
    }

    @Test func hiddenAppsAreListedInTheSettingsAndComeBackFromThere() throws {
        // One that was deleted isn't listed.
        s.prefs.hidden = ["/Applications/Gone.app"]
        for q in ["mail", "notes"] {
            b.type(q)
            b.choose(.hide)
            b.clear()
        }
        b.press(.char(","), .cmd)
        s.send(.openHidden)
        #expect(s.page == .hidden && s.hiddenApps.count == 2)
        s.send(.unhide(s.hiddenApps[0]))
        #expect(s.page == .hidden && !s.hidden("/Applications/Mail.app") && s.hidden("/Applications/Notes.app"))
        #expect(!b.saved.hidden.contains("/Applications/Mail.app"))
        s.send(.unhide(s.hiddenApps[0]))
        #expect(s.hiddenApps.isEmpty)
        b.press(.escape)
        #expect(s.page == .settings && s.shown)
        b.press(.escape)
        #expect(s.page == .search && s.hiddenApps.isEmpty && s.note.isEmpty)
    }

    @Test func anAliasPutsItsAppFirstAlsoWhenTheAppIsHidden() {
        b.type("terminal")
        b.choose(.alias)
        #expect(s.shown && s.naming == "/Applications/Terminal.app" && s.found.count == 1)
        b.type(" Ma ")
        #expect(s.draft == " Ma " && s.query == "terminal")
        b.press(.enter)
        #expect(s.naming.isEmpty && s.query.isEmpty && s.note == "“Ma” now opens Terminal")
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
        s.send(.engine(.off))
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
        b.type("notes")
        b.choose(.alias)
        #expect(s.draft == "y")
        b.backspace()
        b.press(.enter)
        #expect(s.note == "Alias removed" && s.alias("/Applications/Notes.app").isEmpty)
        b.type("notes")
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
