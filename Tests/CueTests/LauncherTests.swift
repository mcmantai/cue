import CoreGraphics
import Foundation
import Testing
@testable import CueCore

/// The launcher: typing, choosing, opening, and going away.
@MainActor struct LauncherTests {
    let b = Bench()
    var s: Launcher { b.s }

    @Test func typingFindsAnAppAndReturnOpensIt() {
        b.type("studio")
        #expect(s.query == "studio" && b.name(0) == "Visual Studio Code")
        b.press(.enter)
        #expect(!s.shown && b.mac.asked.last == "open /Applications/Visual Studio Code.app")
        b.toggle()
        #expect(s.shown && s.query.isEmpty && s.inRow && b.name(0) == "Visual Studio Code")
    }

    // MARK: The row of icons

    @Test func theRowHoldsFavoritesThenRecentAppsThenOpenOnes() {
        // Nothing was opened yet, so only what is open on this Mac.
        #expect(s.inRow && b.names == ["Mail"] && s.isOpen(0) && s.verb(0) == "Switch")
        for q in ["safari", "notes"] { b.open(q) }
        #expect(b.names == ["Notes", "Safari", "Mail"] && !s.isOpen(0) && s.verb(0) == "Open")
        s.prefs.favorites = ["/Applications/Maps.app", "/Applications/Mail.app"]
        s.refilter()
        #expect(b.names == ["Maps", "Mail", "Notes", "Safari"] && s.favorites == 2)
        s.prefs.hidden = ["/Applications/Notes.app"]
        s.refilter()
        #expect(b.names == ["Maps", "Mail", "Safari"])
    }

    @Test func withNothingToPutInTheRowItHoldsTheFirstApps() {
        s.live = []
        s.refilter()
        #expect(s.found.count == 8 && b.name(0) == "Calendar")
    }

    @Test func arrowsMoveAlongTheRowAndDownListsEveryApp() {
        for q in ["safari", "notes"] { b.open(q) }
        b.press(.right)
        #expect(s.selected == 1)
        b.press(.left)
        b.press(.left)
        #expect(s.selected == 2 && s.offset == 0)
        #expect(s.message(for: .up) == nil && s.message(for: .pageDown) == nil)
        b.press(.down)
        #expect(s.all && !s.inRow && s.selected == 0 && s.found.count == 11 && b.name(0) == "Notes")
        // Left and right are for the text there.
        #expect(s.message(for: .right) == nil)
        // Up from the first app goes back, and so does Esc.
        b.press(.up)
        #expect(s.inRow && s.shown)
        b.press(.down)
        b.press(.escape)
        #expect(s.inRow && s.shown)
        b.press(.down)
        b.type("mail")
        b.clear()
        #expect(s.inRow)
        b.press(.down)
        b.reopen()
        #expect(s.inRow)
    }

    @Test func theIconsStandBesideEachOtherInsideTheWindow() {
        s.prefs.favorites = ["Safari", "Notes"].map { "/Applications/\($0).app" }
        s.refilter()
        for i in 1..<8 { #expect(s.tile(i).minX > s.tile(i - 1).maxX) }
        #expect(s.tile(2).minX - s.tile(1).maxX > s.tile(1).minX - s.tile(0).maxX)
        #expect(s.tile(0).minX > 0 && s.tile(7).maxX < Launcher.width)
    }

    // MARK: The list

    @Test func commandAndANumberOpenAnAppInSight() {
        b.press(.char("1"), .cmd)
        #expect(!s.shown && b.mac.asked.last == "open /Applications/Mail.app")
        b.toggle()
        b.all()
        b.press(.char("3"), .cmd)
        #expect(!s.shown && b.mac.asked.last == "open /Applications/Python 3/IDLE.app")
        b.toggle()
        b.all()
        #expect(s.number(0) == nil)
        s.send(.holding(true))
        #expect(s.number(0) == 1 && s.number(7) == 8 && s.number(8) == nil)
        // They count from the first app with at least half of it in sight.
        s.send(.scrolled(Launcher.row * 1.6 + Launcher.head * 2))
        #expect(s.number(1) == nil && s.number(2) == 1)
        let second = b.name(3)
        b.press(.char("2"), .cmd)
        #expect(b.mac.asked.last == "open /Applications/\(second).app" && !s.holding)
        // There is no third row, no ninth, and a number on its own is typed.
        b.toggle()
        b.type("studio")
        b.press(.char("3"), .cmd)
        #expect(s.shown && s.message(for: .char("9"), .cmd) == nil && s.message(for: .char("1")) == nil)
        s.send(.holding(true))
        b.press(.char("k"), .cmd)
        #expect(s.number(0) == nil && s.message(for: .char("1"), .cmd) == nil)
    }

    @Test func theWindowIsAsHighAsTheAppsInSightAndItsTopStaysPut() throws {
        let empty = Launcher.top + Launcher.foot
        #expect(s.searchHeight == Launcher.top + Launcher.strip)
        s.send(.engine(.off))
        for q in ["a", "ma", "studio", "zzz"] {
            s.send(.typed(q))
            #expect(s.searchHeight == empty + CGFloat(min(max(s.found.count, 1), 8)) * Launcher.row)
            let frame = try #require(s.frame(height: s.searchHeight))
            #expect(frame.minX == 10 && frame.maxY == 20 + Launcher.height)
        }
        b.clear()
        b.all()
        #expect(s.searchHeight == empty + Launcher.row * 8 && s.searchHeight + Launcher.said <= Launcher.height)
        // What there is to say gets a line of its own.
        s.launchProblem = "Couldn't open Mail."
        #expect(s.searchHeight == empty + Launcher.row * 8 + Launcher.said && s.saying == ("Couldn't open Mail.", true))
    }

    @Test func movingThePointerSelectsAnAppAndAPointerAtRestDoesNot() {
        b.all()
        s.send(.point(2, CGPoint(x: 300, y: 185)))
        #expect(s.selected == 0)
        s.send(.point(2, CGPoint(x: 301, y: 185)))
        #expect(s.selected == 2)
        b.press(.down)
        s.send(.point(2, CGPoint(x: 301, y: 185)))
        #expect(s.selected == 3)
        s.send(.point(4, CGPoint(x: 301, y: 273)))
        b.press(.char("k"), .cmd)
        #expect(s.menu && s.selected == 4)
        // Behind the menu nothing changes.
        s.send(.point(1, CGPoint(x: 100, y: 141)))
        #expect(s.selected == 4)
    }

    @Test func theAccentIsTheSelectedAppsColour() {
        #expect(b.name(0) == "Mail" && s.accent == 0x3399ff)
        b.all()
        #expect(b.name(0) == "Calendar" && s.accent == 0)
        b.press(.down)
        b.press(.down)
        #expect(b.name(2) == "Mail" && s.accent == 0x3399ff)
        b.type("notes")
        #expect(s.accent == 0xffcc00)
        b.type("zzz")
        #expect(s.target == nil && s.accent == 0)
    }

    @Test func nothingMatchesAndReturnDoesNothing() {
        s.send(.engine(.off))
        b.type("zzz")
        b.press(.down)
        b.press(.enter)
        #expect(s.found.isEmpty && s.shown)
    }

    @Test func scrollingStopsAtBothEndsAndTheSelectionStays() {
        s.send(.scrolled(30))
        #expect(s.offset == 0)
        b.all()
        s.send(.scrolled(30))
        #expect(s.offset == 30 && s.selected == 0)
        s.send(.scrolled(5000))
        #expect(s.offset == Launcher.row * 3)
        s.send(.scrolled(-5000))
        #expect(s.offset == 0)
    }

    @Test func arrowsMoveTheSelectionGoRoundAndScrollItIntoSight() {
        b.all()
        b.press(.down)
        #expect(s.selected == 1 && s.offset == 0)
        for _ in 0..<9 { b.press(.down) }
        #expect(s.selected == 10 && s.offset == Launcher.row * 3)
        b.press(.down)
        #expect(s.selected == 0 && s.offset == 0)
        // A longer jump stops at the end.
        b.press(.pageDown)
        b.press(.pageDown)
        #expect(s.selected == 10)
        b.press(.pageUp)
        b.press(.pageUp)
        #expect(s.selected == 0)
    }

    @Test func theAppsOpenedLastComeFirstAlsoAfterARestart() {
        for q in ["safari", "mail", "safari"] { b.open(q) }
        #expect(b.names == ["Safari", "Mail"])
        #expect(b.saved.recent == ["/Applications/Safari.app", "/Applications/Mail.app"])
        // A search is ordered by how well it matches, whatever was opened.
        b.type("ma")
        #expect(b.names.prefix(2) == ["Mail", "Maps"])
    }

    @Test func onlyEightAppsAreRememberedAndOneThatIsGoneIsNotShown() {
        for q in ["idle", "safari", "notes", "music", "photos", "preview", "terminal", "calendar", "maps"] { b.open(q) }
        #expect(s.found.count == 8 && b.saved.recent.count == 8 && b.name(0) == "Maps" && b.name(7) == "Safari")
        s.prefs.recent[0] = "/Applications/Gone.app"
        s.refilter()
        #expect(b.name(0) == "Calendar" && b.name(7) == "Mail")
        s.send(.launch(1))
        #expect(!s.shown && s.launchProblem == "Couldn't open Terminal.")
    }

    @Test func anAppThatDoesNotOpenBringsCueBackToSaySo() {
        b.type("mail")
        b.press(.enter)
        #expect(!s.shown)
        s.send(.openFailed)
        #expect(s.shown && s.launchProblem == "Couldn't open Mail.")
    }

    @Test func escapeTheShortcutAndLosingTheKeyboardAllHideTheLauncher() {
        b.press(.escape)
        #expect(!s.shown)
        b.reopen()
        #expect(!s.shown)
        b.toggle()
        s.send(.focus(false))
        #expect(s.shown)
        s.send(.focus(true))
        s.send(.focus(false))
        #expect(!s.shown)
    }

    // MARK: The menu that ⌘K opens

    @Test func theMenuOffersActionsAndQuitOnlyWhileTheAppRuns() {
        b.type("calendar")
        let before = s.searchHeight
        b.press(.char("k"), .cmd)
        #expect(s.menu && s.actions == [.open, .reveal, .copyPath, .favorite, .alias, .hide])
        // It has a window of its own, so this one stays as it is.
        #expect(s.searchHeight == before)
        b.press(.down)
        #expect(s.action == 1 && s.selected == 0)
        b.press(.up)
        b.press(.up)
        #expect(s.action == 5)
        // Esc closes the menu, not the launcher.
        b.press(.escape)
        #expect(!s.menu && s.shown && s.query == "calendar")
        b.clear()
        b.type("mail")
        b.press(.char("k"), .cmd)
        #expect(s.actions == [.open, .reveal, .copyPath, .favorite, .alias, .hide, .quit])
        b.press(.char("k"), .cmd)
        #expect(!s.menu && s.shown)
    }

    @Test func theOtherButtonOpensTheMenuForTheAppUnderIt() {
        b.all()
        s.send(.actionsFor(2))
        #expect(s.menu && s.selected == 2 && b.name(2) == "Mail" && s.title(.open, s.apps[s.target!]) == "Switch to")
        b.press(.escape)
        s.send(.actionsFor(99))
        #expect(!s.menu)
        // Not for what isn't an app.
        b.type("zzz")
        s.send(.actionsFor(0))
        #expect(!s.menu)
    }

    @Test func theMenuIsUnderTheIconOrBesideTheNameAndNotPastTheSides() {
        s.live = []
        s.refilter()
        for i in 0..<8 {
            s.send(.actionsFor(i))
            #expect(s.menuPlace.x >= 0 && s.menuPlace.x + Launcher.menuWidth <= Launcher.width && s.menuPlace.y > Launcher.top + Launcher.tile.height)
        }
        b.press(.escape)
        b.all()
        s.send(.actionsFor(0))
        let first = s.menuPlace.y
        s.send(.actionsFor(1))
        #expect(s.menuPlace.y == first + Launcher.row)
    }

    @Test func anActionPutsTheLauncherAwayAndItsShortcutWorksWithoutTheMenu() {
        b.all()
        b.press(.char("k"), .cmd)
        b.press(.down)
        b.press(.enter)
        #expect(!s.shown && !s.menu && b.mac.asked.last == "reveal /Applications/Calendar.app")
        b.toggle()
        b.press(.enter, .cmd)
        #expect(!s.shown)
        b.toggle()
        b.all()
        b.press(.char("c"), [.cmd, .shift])
        #expect(!s.shown && b.mac.asked.last == "copy /Applications/Calendar.app")
    }

    @Test func thereAreNoActionsForAnUpdateOrForNothing() {
        s.send(.updateChecked(version: "9.0.0", notes: ""))
        b.type("update cue")
        b.press(.char("k"), .cmd)
        #expect(s.found == [.update, .web(.google)] && !s.menu)
        b.type("zzz")
        b.press(.char("k"), .cmd)
        #expect(s.found == [.web(.google)] && !s.menu)
    }
}
