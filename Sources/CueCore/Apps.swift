import Foundation

/// An app on this Mac.
public struct App: Equatable, Sendable {
    public var name: String
    public var path: String
    /// What its file is called, when that isn't its name. It is found by either.
    public var file = ""

    public init(name: String, path: String, file: String = "") {
        self.name = name
        self.path = path
        self.file = file
    }
}

/// The apps on this Mac, and searching them by name.
public enum Apps {
    /// How many folders deep to look inside an Applications folder, for apps such as Python's.
    private static let depth = 3

    private static func collect(_ dir: String, _ depth: Int, _ files: Files, into out: inout [App]) {
        // A folder that is missing or can't be read has no apps to offer.
        guard let names = files.list(dir) else { return }
        for name in names where !name.hasPrefix(".") {
            let path = "\(dir)/\(name)"
            if name.hasSuffix(".app") {
                out.append(App(name: String(name.dropLast(4)), path: path))
            } else if depth > 1 && files.isFolder(path) {
                collect(path, depth - 1, files, into: &out)
            }
        }
    }

    /// Every app, by name. An app of the user's own comes before one of the same name in the system.
    public static func scan(home: String, files: Files) -> [App] {
        var out: [App] = []
        for dir in ["\(home)/Applications", "/Applications", "/System/Applications"] { collect(dir, depth, files, into: &out) }
        let finder = "/System/Library/CoreServices/Finder.app"
        if files.exists(finder) { out.append(App(name: "Finder", path: finder)) }
        return sorted(out)
    }

    public static func sorted(_ apps: [App]) -> [App] {
        apps.enumerated().map { (key: $1.name.lowercased(), index: $0, app: $1) }
            .sorted { ($0.key, $0.index) < ($1.key, $1.index) }.map(\.app)
    }

    /// Where in the name the match is, best first.
    private enum Place: Int { case start, word, initials, inside }

    /// The apps to show for `query`, best first, as positions in `apps`. All of them when it is blank.
    /// A name matches when it holds what was typed, letters together and in order, or when its words start
    /// with those letters, as in "vsc" for Visual Studio Code. Accents make no difference.
    public static func search(_ apps: [App], _ query: String) -> [Int] {
        let q = plain(query.trimmed)
        if q.isEmpty { return Array(apps.indices) }
        // Better places first, then shorter names, then the order given.
        return apps.indices.compactMap { i in best(q, apps[i]).map { ($0.rawValue, apps[i].name.utf8.count, i) } }.sorted(by: <).map(\.2)
    }

    /// Whether a search for `query` finds something with this name.
    static func matches(_ name: String, _ query: String) -> Bool { place(plain(query.trimmed), name) != nil }

    /// Whether two texts are the same to a search.
    public static func same(_ a: String, _ b: String) -> Bool { plain(a.trimmed) == plain(b.trimmed) }

    /// Whether `text` starts with `query`.
    public static func starts(_ text: String, _ query: String) -> Bool { plain(text).starts(with: plain(query.trimmed)) }

    /// Whether `query` is the app's whole name, or its file's.
    public static func named(_ app: App, _ query: String) -> Bool { same(app.name, query) || (!app.file.isEmpty && same(app.file, query)) }

    private static func best(_ q: [Unicode.Scalar], _ app: App) -> Place? {
        let places = [place(q, app.name), app.file.isEmpty ? nil : place(q, app.file)]
        return places.compactMap { $0 }.min { $0.rawValue < $1.rawValue }
    }

    private static func place(_ q: [Unicode.Scalar], _ name: String) -> Place? {
        let low = plain(name)
        if low.starts(with: q) { return .start }
        let c = Array(name.unicodeScalars)
        var initials = Array(low.prefix(1))
        // A capital starts a word too, as in FaceTime.
        for i in c.indices.dropFirst() where (letter(c[i]) && !letter(c[i - 1])) || (upper(c[i]) && !upper(c[i - 1])) {
            let rest = plain(c[i...])
            if rest.starts(with: q) { return .word }
            initials += rest.prefix(1)
        }
        if initials.starts(with: q) { return .initials }
        return low.contains(q) ? .inside : nil
    }

    private static func upper(_ c: Unicode.Scalar) -> Bool { ("A"..."Z").contains(c) }
    private static func letter(_ c: Unicode.Scalar) -> Bool { upper(c) || ("a"..."z").contains(c) || !c.isASCII }

    /// `text` as it is compared: in lower case, without accents. In single characters, since a letter and an
    /// accent after it are one to Swift.
    private static func plain(_ text: String) -> [Unicode.Scalar] {
        text.lowercased().unicodeScalars.compactMap { c in
            if c.isASCII { return c }
            // An accent can also be a character of its own, after its letter.
            return ("\u{300}"..."\u{36f}").contains(c) ? nil : bare[c] ?? c
        }
    }

    private static func plain(_ text: ArraySlice<Unicode.Scalar>) -> [Unicode.Scalar] {
        var s = String.UnicodeScalarView()
        s.append(contentsOf: text)
        return plain(String(s))
    }

    /// The letter without its accent, for each that has one.
    private static let bare: [Unicode.Scalar: Unicode.Scalar] = {
        var out: [Unicode.Scalar: Unicode.Scalar] = [:]
        for line in accented {
            let all = line.unicodeScalars
            for c in all.dropFirst() { out[c] = all.first }
        }
        return out
    }()

    /// Letters with an accent, each line after the letter it is without one.
    private static let accented = [
        "aàáâãäåāăąǎǟǡǻȁȃȧḁạảấầẩẫậắằẳẵặ",
        "bḃḅḇ",
        "cçćĉċčḉ",
        "dďḋḍḏḑḓđ",
        "eèéêëēĕėęěȅȇȩḕḗḙḛḝẹẻẽếềểễệ",
        "fḟ",
        "gĝğġģǧǵḡ",
        "hĥȟḣḥḧḩḫẖħ",
        "iìíîïĩīĭįǐȉȋḭḯỉịı",
        "jĵǰ",
        "kķǩḱḳḵ",
        "lĺļľḷḹḻḽł",
        "mḿṁṃ",
        "nñńņňǹṅṇṉṋ",
        "oòóôõöōŏőơǒǫǭȍȏȫȭȯȱṍṏṑṓọỏốồổỗộớờởỡợøǿ",
        "pṕṗ",
        "rŕŗřȑȓṙṛṝṟ",
        "sśŝşšșṡṣṥṧṩ",
        "tţťțṫṭṯṱẗŧ",
        "uùúûüũūŭůűųưǔǖǘǚǜȕȗṳṵṷṹṻụủứừửữự",
        "vṽṿ",
        "wŵẁẃẅẇẉẘ",
        "xẋẍ",
        "yýÿŷȳẏẙỳỵỷỹ",
        "zźżžẑẓẕ",
        "αά",
        "εέ",
        "ηή",
        "ιΐίϊ",
        "οό",
        "υΰϋύ",
        "ωώ",
        "гѓ",
        "еѐё",
        "ийѝ",
        "кќ",
        "уў",
        "ії",
    ]
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
