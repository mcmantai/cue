import CoreGraphics
import Foundation
import Testing
@testable import CueCore

/// The rows that aren't apps: sums and the web.
@MainActor struct RowsTests {
    let b = Bench()
    var s: Launcher { b.s }

    @Test(arguments: [
        ("18*24", "432"), ("18 x 24 =", "432"), ("1+2*3", "7"), ("(1+2)*3", "9"), ("10-4-3", "3"), ("100/4/5", "5"), ("12÷4×2", "6"), ("7−2", "5"),
        ("0.1+0.2", "0.3"), (".5+.5", "1"), ("1/3", "0.3333333333"), ("1/3*3", "1"), ("2/3000", "0.0006666666667"), ("-3+5", "2"), ("2*-3", "-6"),
        ("2^10", "1024"), ("2^3^2", "512"), ("-2^2", "-4"), ("2^-1", "0.5"), ("9^0.5", "3"), ("0-0", "0"),
        ("200+10%", "220"), ("200-10%", "180"), ("200*10%", "20"), ("50%", "0.5"),
        ("1,000*2", "2000"), ("99999999*99999999", "9999999800000001"),
    ])
    func aSumIsWorkedOut(_ sum: String, _ answer: String) { #expect(Sums.answer(sum) == answer) }

    @Test(arguments: ["", " ", "42", "-5", "(5)", "1,000", "18*", "*3", "(1+2", "1+2)", "()", "1/0", "1/(2-2)", "0^-1", "(0-4)^0.5", "1 2 3 +", "7-Zip", "x", "1.2.3+1",
                      "1,5+1", "10%3", "10^40", "10^100*10^100", "9^9^9", "1=1", "+", "%", "٣+٤", String(repeating: "(", count: 5000)])
    func whatIsNotAWholeSumHasNoAnswer(_ text: String) { #expect(Sums.answer(text) == nil) }

    @Test func decimalsAreWrittenAsTheMacWritesThem() {
        #expect(Sums.answer("1,5*3", decimal: ",") == "4,5")
        #expect(Sums.answer("1.000*2", decimal: ",") == "2000")
        #expect(Sums.answer("1.5*3", decimal: ",") == nil)
        b.mac.decimal = ","
        b.type("1/4")
        #expect(b.names == ["0,25"])
    }

    @Test func returnCopiesTheAnswer() {
        b.type("18*24")
        #expect(s.found == [.answer("432")] && s.verb(0) == "Copy" && s.target == nil && s.accent == 0)
        // It is written large.
        #expect(s.rowHeight(0) == Launcher.answer && s.above(1) == Launcher.answer)
        // It isn't an app, so it has no actions and no path.
        b.press(.char("k"), .cmd)
        b.press(.char("c"), [.cmd, .shift])
        #expect(!s.menu && s.shown)
        b.press(.enter)
        #expect(!s.shown && b.mac.asked.last == "copy 432" && b.saved.recent.isEmpty)
    }

    @Test func anAnswerComesBeforeTheAppsUnlessOneIsCalledThat() {
        let b = Bench(more: ["1-2 Go", "3-1"])
        b.type("1-2")
        #expect(b.names == ["-1", "1-2 Go"])
        b.clear()
        b.type("3-1")
        #expect(b.names == ["3-1", "2"])
        // Nor does it take the place of an alias.
        b.clear()
        b.type("mail")
        b.choose(.alias)
        b.type("2+2")
        b.press(.enter)
        b.type("2+2")
        #expect(b.names == ["Mail", "4"])
    }

    @Test func theWebIsOnlySearchedWhenNothingElseMatches() {
        b.type(" c++ & café ")
        #expect(b.names == ["Search Google for “c++ & café”"] && s.verb(0) == "Search" && s.listHeight == Launcher.top + Launcher.row + Launcher.foot)
        #expect(!b.mac.asked.contains { $0.hasPrefix("browse") })
        b.press(.enter)
        #expect(!s.shown && b.mac.asked.last == "browse https://www.google.com/search?q=c%2B%2B%20%26%20caf%C3%A9")
        s.send(.openFailed)
        #expect(s.shown && s.launchProblem == "Couldn't open your browser.")
        // Not while an app matches, nor for nothing.
        b.type("mail")
        #expect(b.names == ["Mail"])
        s.send(.typed("  "))
        #expect(s.found.count == 11)
    }

    @Test func theWebIsSearchedWhereTheUserChose() {
        s.send(.engine(.duck))
        b.type("zzz")
        b.press(.char("1"), .cmd)
        #expect(b.mac.asked.last == "browse https://duckduckgo.com/?q=zzz")
        s.send(.engine(.bing))
        #expect(Engine.bing.url("a b")?.absoluteString == "https://www.bing.com/search?q=a%20b")
        s.send(.engine(.off))
        b.toggle()
        b.type("zzz")
        #expect(s.found.isEmpty)
    }

    @Test func cuesOwnPagesAreFoundByTypingBelowTheApps() {
        let b = Bench(more: ["System Settings"]), s = b.s
        b.type("se")
        // Two letters are too few.
        #expect(b.names == ["System Settings"])
        b.type("t")
        #expect(b.names == ["System Settings", "Cue Settings"] && s.verb(1) == "Open")
        b.press(.down)
        #expect(s.target == nil && s.accent == 0)
        b.press(.char("k"), .cmd)
        #expect(!s.menu)
        b.press(.enter)
        #expect(s.page == .settings && s.shown)
        // Back to where it was found.
        b.press(.escape)
        #expect(s.page == .search && s.query == "set" && s.selected == 1)
        for (text, page) in [("what", Page.notes), ("your apps", .yours)] {
            s.send(.typed(text))
            b.press(.enter)
            #expect(s.page == page)
            b.press(.escape)
        }
        s.send(.typed("quit cue"))
        #expect(b.names == ["Quit Cue"] && s.verb(0) == "Quit")
        b.press(.enter)
        #expect(b.mac.asked.last == "quit Cue")
        #expect(b.saved.recent.isEmpty)
    }

    @Test func aTakenBackUpdateLeavesTheList() {
        s.send(.updateChecked(version: "9.0.0", notes: ""))
        b.type("update")
        #expect(s.found == [.update])
        s.send(.updateChecked(version: "0.0.7", notes: ""))
        #expect(s.found == [.web(.google)])
    }
}
