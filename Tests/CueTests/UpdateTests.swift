import Testing
@testable import CueCore

/// Offering a new version, and reading what GitHub says about it.
@MainActor struct UpdateTests {
    let b = Bench()
    var s: Launcher { b.s }

    func found(_ version: String = "9.0.0") { s.send(.updateChecked(version: version, notes: "## What's Changed\n* Quicker search")) }

    @Test func aNewVersionWaitsForAYesAndNothingIsInstalledBeforeIt() {
        #expect(!s.hinting)
        found()
        #expect(s.hinting && s.page == .search && s.newest == "9.0.0" && s.notes.map(\.text) == ["What's Changed", "Quicker search"])
        s.send(.openUpdate)
        #expect(s.page == .update && s.work == .idle && !b.mac.asked.contains("install"))
        b.press(.enter)
        #expect(s.work == .installing && b.mac.asked.last == "install")
        // Leaving while it installs doesn't count as a no.
        b.press(.escape)
        #expect(s.page == .search && s.prefs.skipped == "" && s.hinting)
        s.send(.updateFailed(.untrusted))
        #expect(s.work == .idle && s.updateProblem.contains("genuine"))
    }

    @Test func aVersionForANewerMacOSIsNotInstalledAndSaidToBe() {
        found()
        s.send(.update)
        s.send(.updateFailed(.system))
        #expect(s.work == .idle && s.updateProblem == "Cue 9.0.0 needs a newer macOS. You still have 0.0.7.")
        #expect(!Release.newer("26.0", than: "26.0.0") && !Release.newer("26.0", than: "26.6.2") && Release.newer("27.0", than: "26.6.2"))
    }

    @Test func anInstalledUpdateQuitsCue() {
        found()
        s.send(.update)
        s.send(.updateInstalled)
        #expect(b.mac.asked.last == "quit Cue")
    }

    @Test func notNowHidesTheHintForThatVersionAlsoAfterARestart() {
        found()
        // Offered once the launcher is shown again.
        b.type("upd")
        #expect(b.name(0) == "Update Cue to 9.0.0")
        b.press(.enter)
        #expect(s.page == .update && s.shown)
        // Only looking at it doesn't count as a no.
        b.press(.escape)
        #expect(s.page == .search && s.hinting && b.saved.skipped.isEmpty)
        s.send(.openUpdate)
        s.send(.notNow)
        #expect(s.page == .search && s.work == .idle && !s.hinting && b.saved.skipped == "9.0.0")
        found()
        #expect(!s.hinting)
        found("9.0.1")
        #expect(s.hinting)
    }

    @Test func theUpdateGoesBackToTheSettingsWhenItWasOpenedFromThere() {
        found()
        b.press(.char(","), .cmd)
        s.send(.typed("updates"))
        #expect(s.settings == [.updates] && s.note(.updates) == "9.0.0 is ready")
        b.press(.enter)
        #expect(s.page == .update)
        b.press(.escape)
        #expect(s.page == .settings && s.settings[s.chosen] == .updates && s.filter.isEmpty)
        b.press(.escape)
        #expect(s.page == .search)
    }

    @Test func theUpdateIsFoundByTypingButIsNotListedAmongTheApps() {
        found()
        b.reopen()
        #expect(s.found.count == 11 && !b.names.contains { $0.hasPrefix("Update") })
    }

    @Test func checkingByHandSaysHowItWentAndTheDailyCheckFailsQuietly() {
        s.send(.updateFailed(.network))
        #expect(s.updateProblem.isEmpty)
        s.send(.checkNow)
        #expect(s.work == .checking && b.mac.asked.last == "check")
        s.send(.updateFailed(.network))
        #expect(s.work == .idle && !s.updateProblem.isEmpty)
        s.send(.checkNow)
        found("0.0.7")
        #expect(s.upToDate && s.newest.isEmpty && s.updateProblem.isEmpty)
        s.send(.watchUpdates)
        #expect(!s.prefs.updates && !b.saved.updates && b.mac.asked.last == "watch false")
    }

    @Test func theQPulsesForAMomentAfterTheLauncherOpensAndNeverWhileItIsHidden() {
        #expect(!s.calm)
        b.toggle()
        #expect(!s.shown && s.calm)
        b.toggle()
        // Left over from the first time.
        s.send(.rest(1))
        #expect(!s.calm)
        s.send(.rest(2))
        #expect(s.calm)
        s.work = .installing
        #expect(!s.calm)
        s.still = true
        #expect(s.calm)
    }

    @Test func versionsCompareByNumberAndAnythingOddIsNotNewer() {
        for (a, b) in [("0.1.0", "0.0.0"), ("0.10.0", "0.9.9"), ("1.0", "0.9")] { #expect(Release.newer(a, than: b)) }
        for (a, b) in [("0.1.0", "0.1.0"), ("0.1", "0.1.0"), ("0.1.0", "0.2.0"), ("", "0.0.0"), ("1.0-beta", "0.0.0"), ("+1.0", "0.0.0")] { #expect(!Release.newer(a, than: b)) }
    }

    @Test func releaseNotesReadWithoutLinksAndWhatGitHubAdds() {
        let n = Release.read("## What's Changed\r\n* **Faster** `search` by @me in https://github.com/x/y/pull/3\n\n- See [the guide](https://x.y) now\n**Full Changelog**: https://x.y")
        #expect(n.map(\.text) == ["What's Changed", "Faster search", "See the guide now"])
        #expect(Release.read("").isEmpty)
    }

    @Test func releaseNotesKeepTheirHeadingsAndBullets() {
        let n = Release.read("Finds apps by **initials**.\r\n\r\n## What's in it\r\n\r\n- `vsc` finds it.\n* So does [this](https://x.y).\n\n**Full Changelog**: https://x.y")
        #expect(n == [
            .init(kind: .text, text: "Finds apps by initials."), .init(kind: .heading, text: "What's in it"),
            .init(kind: .bullet, text: "vsc finds it."), .init(kind: .bullet, text: "So does this."),
        ])
    }

    @Test func theVersionInTheSettingsOpensItsNotesAndEscapeGoesBack() {
        b.press(.char(","), .cmd)
        s.send(.openNotes)
        #expect(s.page == .notes && s.reading == .loading && b.mac.asked.last == "notes 0.0.7")
        s.send(.notes(nil))
        #expect(s.reading == .failed)
        b.press(.escape)
        s.send(.openNotes)
        #expect(s.reading == .loading)
        s.send(.notes("Finds more.\n\n## What's in it\n\n- Type `vsc`."))
        #expect(s.reading == .done && s.story.count == 3 && s.story[1].kind == .heading)
        b.press(.escape)
        #expect(s.page == .settings && s.shown)
        // Not asked for again.
        let count = b.mac.asked.count
        s.send(.openNotes)
        #expect(s.page == .notes && s.reading == .done && b.mac.asked.count == count)
        b.toggle()
        #expect(!s.shown && s.page == .search)
    }
}
