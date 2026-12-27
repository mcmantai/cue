import Testing
@testable import CueCore

/// Which apps there are, and what a search finds.
struct SearchTests {
    @MainActor @Test func appsAreFoundInFoldersButNotInsideOtherApps() {
        let b = Bench()
        b.all()
        #expect(b.s.shown && b.s.apps.count == 11 && b.names.prefix(2) == ["Calendar", "IDLE"])
    }

    @MainActor @Test func anAppGoesByTheNameMacOSShowsAndIsFoundByItsFilesNameToo() {
        let b = Bench(more: ["FindMy"])
        for q in ["find my", "findmy"] {
            b.s.send(.typed(q))
            #expect(b.name(0) == "Find My")
        }
    }

    private func found(_ names: [String], _ query: String) -> [String] { Apps.search(names.map { App(name: $0, path: "") }, query).map { names[$0] } }

    @Test func aSearchFindsOnlyNamesThatHoldItsLettersTogether() {
        let mac = ["Bluetooth File Exchange", "FaceTime", "Finder", "FindMy", "Magnifier", "Safari", "System Information"]
        #expect(found(mac, "fi") == ["Finder", "FindMy", "Bluetooth File Exchange", "Magnifier"])
        #expect(found(mac, "FIND") == ["Finder", "FindMy"])
        #expect(found(mac, " system inf ") == ["System Information"])
        #expect(found(mac, "sfr") == [])
        #expect(found(mac, " ") == mac)
    }

    @Test func theStartOfTheNameComesFirstThenTheStartOfAWordThenTheMiddle() {
        let dev = ["Xcode", "Café Écran", "CodeRunner", "FaceTime", "Sentiment", "Visual Studio Code"]
        #expect(found(dev, "code") == ["CodeRunner", "Visual Studio Code", "Xcode"])
        #expect(found(dev, "tim") == ["FaceTime", "Sentiment"])
        #expect(found(dev, "écr") == ["Café Écran"])
    }

    @Test func theFirstLettersOfANamesWordsFindIt() {
        let dev = ["Visual Studio Code", "Microsoft Word", "FaceTime", "FTP Client", "My Ftp", "App Store"]
        #expect(found(dev, "vsc") == ["Visual Studio Code"])
        #expect(found(dev, "VS") == ["Visual Studio Code"])
        #expect(found(dev, "ft") == ["FTP Client", "My Ftp", "FaceTime", "Microsoft Word"])
        // Only from the first word on, and with none left out.
        #expect(found(dev, "sc") == [])
        #expect(found(dev, "vc") == [])
    }

    @Test func accentsMakeNoDifference() {
        // The last one has its accents as characters of their own, as some disks keep them.
        let names = ["Café Écran", "Cafeteria", "Łódź", "Cafe\u{301} Noir"]
        for q in ["cafe", "café", "CAFÉ", "cafe\u{301}"] { #expect(found(names, q) == ["Cafeteria", "Cafe\u{301} Noir", "Café Écran"]) }
        #expect(found(names, "ecr") == ["Café Écran"])
        #expect(found(names, "ce") == ["Café Écran"])
        #expect(found(names, "lodz") == ["Łódź"])
    }

    @Test func anAppIsFoundByTheFirstLettersOfItsFilesNameToo() {
        #expect(Apps.search([App(name: "Code", path: "", file: "Visual Studio Code")], "vsc") == [0])
    }
}
