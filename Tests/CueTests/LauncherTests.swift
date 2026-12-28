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
        #expect(s.shown && s.query.isEmpty && s.found.count == 11 && b.name(0) == "Visual Studio Code" && s.part(0) == "Recent" && s.isOpen(1) == false)
    }

    // MARK: The list

    @Test func commandAndANumberOpenAnAppInSight() {
        b.press(.char("3"), .cmd)
        #expect(!s.shown && b.mac.asked.last == "open /Applications/Mail.app")
        b.toggle()
        #expect(s.number(0) == nil)
        s.send(.holding(true))
        #expect(s.number(0) == 1 && s.number(7) == 8 && s.number(8) == nil)
        // They count from the first app with at least half of it in sight.
        s.send(.scrolled(Launcher.row * 1.6 + Launcher.head))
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
        // A longer list shows that it goes on: the ninth app is partly in sight.
        let most = Launcher.top + Launcher.row * 8 + Launcher.peek
        #expect(s.listHeight == most && s.more.below)
        for q in ["a", "ma", "studio", "zzz"] {
            s.send(.typed(q))
            #expect(s.listHeight == empty + CGFloat(min(max(s.found.count, 1), 8)) * Launcher.row)
            let frame = try #require(s.frame(height: s.listHeight))
            #expect(frame.minX == 10 && frame.maxY == 20 + Launcher.height)
        }
        b.clear()
        #expect(s.listHeight == most && s.listHeight + Launcher.said <= Launcher.height)
        // What there is to say gets a line of its own.
        s.launchProblem = "Couldn't open Mail."
        #expect(s.listHeight == most + Launcher.said && s.saying == ("Couldn't open Mail.", true))
    }

    @Test func movingThePointerSelectsAnAppAndAPointerAtRestDoesNot() {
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
        #expect(s.offset == 30 && s.selected == 0)
        s.send(.scrolled(5000))
        #expect(s.offset == Launcher.row * 3 + Launcher.foot - Launcher.peek && !s.more.below)
        s.send(.scrolled(-5000))
        #expect(s.offset == 0)
    }

    @Test func arrowsMoveTheSelectionGoRoundAndScrollItIntoSight() {
        b.press(.down)
        #expect(s.selected == 1 && s.offset == 0)
        b.press(.up)
        b.press(.up)
        #expect(s.selected == 10 && s.offset == Launcher.row * 3 + Launcher.foot - Launcher.peek)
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
        #expect(s.recent == 2 && s.found.count == 11 && b.names.prefix(3) == ["Safari", "Mail", "Calendar"])
        // Both lines and seven apps, and a part of the eighth.
        #expect(s.listHeight == Launcher.top + Launcher.head * 2 + Launcher.row * 7 + Launcher.peek)
        #expect(b.saved.recent == ["/Applications/Safari.app", "/Applications/Mail.app"])
        // A search is ordered by how well it matches, whatever was opened.
        b.type("ma")
        #expect(b.names.prefix(2) == ["Mail", "Maps"])
    }

    @Test func onlyFiveAppsAreRememberedAndOneThatIsGoneIsNotShown() {
        for q in ["notes", "music", "photos", "preview", "terminal", "maps"] { b.open(q) }
        #expect(s.recent == 5 && b.saved.recent.count == 5 && b.name(0) == "Maps" && b.name(4) == "Music")
        s.prefs.recent[0] = "/Applications/Gone.app"
        s.refilter()
        #expect(s.recent == 4 && b.name(0) == "Terminal")
        s.send(.launch(1))
        #expect(!s.shown && s.launchProblem == "Couldn't open Preview.")
    }

    @Test func anAppThatDoesNotOpenBringsCueBackToSaySo() {
        b.type("mail")
        b.press(.enter)
        #expect(!s.shown)
        s.send(.openFailed)
        #expect(s.shown && s.launchProblem == "Couldn't open Mail.")
    }

    @Test func escapeClearsWhatWasTypedBeforeItClosesCue() {
        b.type("mail")
        b.press(.escape)
        #expect(s.shown && s.query.isEmpty && s.found.count == 11)
        b.press(.escape)
        #expect(!s.shown)
    }

    @Test func tabGoesFromOnePartOfTheListToTheNextAndTheNameOfThePartStaysInSight() {
        // Nothing to go to in a list without parts.
        b.press(.tab)
        #expect(s.selected == 0 && s.partInSight.isEmpty)
        s.prefs.favorites = ["Safari", "Mail"].map { "/Applications/\($0).app" }
        s.prefs.recent = ["Notes", "Maps"].map { "/Applications/\($0).app" }
        s.refilter()
        #expect(s.partInSight == "Favorites" && s.more == (false, true))
        b.press(.tab)
        #expect(b.name(s.selected) == "Notes")
        b.press(.down)
        b.press(.tab)
        #expect(b.name(s.selected) == "Calendar")
        // As far up as it goes: the end of the list is in sight.
        #expect(!s.more.below && s.more.above)
        b.press(.tab)
        #expect(s.selected == 0 && s.offset == 0)
        b.press(.tab, .shift)
        #expect(b.name(s.selected) == "Calendar")
        s.send(.scrolled(Launcher.row * 2 + Launcher.head))
        #expect(s.partInSight == "Recent")
        b.type("ma")
        b.press(.tab)
        #expect(s.selected == 0 && s.partInSight.isEmpty)
    }

    @Test func theSelectedAppStaysClearOfTheEdgeThatFades() {
        for _ in 0..<8 { b.press(.down) }
        #expect(s.above(9) + Launcher.fade <= s.offset + s.view && s.more.below)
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
        let before = s.listHeight
        b.press(.char("k"), .cmd)
        #expect(s.menu && s.actions == [.open, .reveal, .copyPath, .favorite, .alias, .hide])
        // It has a window of its own, so this one stays as it is.
        #expect(s.listHeight == before)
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

    @Test func theMenuIsBesideTheNameItIsFor() {
        s.send(.actionsFor(0))
        let first = s.menuPlace
        #expect(first.x + Launcher.menuWidth <= Launcher.width && first.y > Launcher.top)
        s.send(.actionsFor(1))
        #expect(s.menuPlace.y == first.y + Launcher.row)
    }

    @Test func anActionPutsTheLauncherAwayAndItsShortcutWorksWithoutTheMenu() {
        b.press(.char("k"), .cmd)
        b.press(.down)
        b.press(.enter)
        #expect(!s.shown && !s.menu && b.mac.asked.last == "reveal /Applications/Calendar.app")
        b.toggle()
        b.press(.enter, .cmd)
        #expect(!s.shown)
        b.toggle()
        b.press(.char("c"), [.cmd, .shift])
        #expect(!s.shown && b.mac.asked.last == "copy /Applications/Calendar.app")
    }

    @Test func thereAreNoActionsForAnUpdateOrForNothing() {
        s.send(.updateChecked(version: "9.0.0", notes: ""))
        b.type("update cue")
        b.press(.char("k"), .cmd)
        #expect(s.found == [.update] && !s.menu)
        b.type("zzz")
        b.press(.char("k"), .cmd)
        #expect(s.found == [.web(.google)] && !s.menu)
    }
}
