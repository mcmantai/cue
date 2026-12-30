import CoreGraphics

/// The list: what is in it, which app is selected, and how high the window is around them.
extension Launcher {
    public static let width: CGFloat = 680
    /// The search field's part of the window.
    public static let top: CGFloat = 66
    /// The most the window is high with a list of apps. The settings are a little higher.
    public static let height: CGFloat = 510
    public static let row: CGFloat = 44
    /// What a sum comes to is written large.
    public static let answer: CGFloat = row * 2
    /// The line that says "Favorites", "Recent" or "All apps", above the first app it is about.
    public static let head: CGFloat = row / 2
    /// Below the last app.
    public static let foot: CGFloat = 10
    /// How much of the list fades out where it goes on below. The selected app stays clear of it.
    public static let fade: CGFloat = 32
    /// A line below everything else, that says what was done or went wrong.
    public static let said: CGFloat = 32
    /// The most apps that have a number, and about how many are in sight.
    static let rows = 8
    /// How much of a row is in sight at the end of a list that goes on, so that it doesn't look as if it ended there.
    static let peek: CGFloat = 36
    /// How many of the apps opened lately are remembered.
    static let mostRecent = 5

    /// Whether app `i` in the list has a line above it that starts a part of the list.
    public func headed(_ i: Int) -> Bool {
        let first = favorites + recent
        return query.trimmed.isEmpty && naming.isEmpty && first > 0 && (i == 0 || i == favorites || i == first)
    }

    /// The name of the part of the list that starts at app `i`.
    public func part(_ i: Int) -> String { i < favorites ? "Favorites" : i < favorites + recent ? "Recent" : inside ? "All repos" : "All apps" }

    /// Whether that line is in the list. The first has a place of its own above it, where the name of the part in sight stays.
    public func lined(_ i: Int) -> Bool { i > 0 && headed(i) }

    /// The room for that name, and where the list starts below it.
    private var pinned: CGFloat { headed(0) ? Self.head : 0 }
    public var listTop: CGFloat { Self.top + pinned }

    /// The name of the part of the list that is in sight, or "" when it has no parts.
    public var partInSight: String {
        guard headed(0) else { return "" }
        let i = found.indices.last { headed($0) && above($0) + (lined($0) ? Self.head / 2 : 0) <= offset }
        return part(i ?? 0)
    }

    public func rowHeight(_ i: Int) -> CGFloat {
        if case .answer = found[i] { return Self.answer }
        return lined(i) ? Self.row + Self.head : Self.row
    }

    /// How far down the list app `i` starts, its line included.
    public func above(_ i: Int) -> CGFloat { found.indices.prefix(i).reduce(0) { $0 + rowHeight($1) } }

    /// How high the list is with everything in it, and how much of that is on screen.
    var total: CGFloat { above(found.count) + Self.foot }
    var view: CGFloat { Self.seen(found.indices.lazy.map(rowHeight), total, room: Self.room - pinned) }

    /// The most room for a list, with the line below it that says something.
    static let room = height - top - said
    /// How much of a list to show: all of it when there is room, and otherwise up to a part of a row.
    static func seen(_ rows: some Sequence<CGFloat>, _ total: CGFloat, room: CGFloat) -> CGFloat {
        if total <= room { return total }
        var end: CGFloat = 0, cut = room
        for high in rows {
            end += high
            if end - row + peek > room { break }
            cut = end - row + peek
        }
        return cut
    }

    /// Whether the list goes on above and below what is in sight.
    public var more: (above: Bool, below: Bool) {
        page == .yours ? (ownScroll > 0, ownScroll + ownView < ownTotal) : (offset > 0, offset + view < total)
    }

    /// About how many apps are in sight.
    var inSight: Int { min(found.count, favorites + recent > 0 ? Self.rows - 1 : Self.rows) }

    /// The app that ⌘1 opens: the first with at least half of it in sight.
    var firstInSight: Int {
        var end: CGFloat = 0
        for i in found.indices {
            end += rowHeight(i)
            if end - Self.row / 2 >= offset { return i }
        }
        return 0
    }

    /// The number that opens app `i` with ⌘, while that is held down.
    public func number(_ i: Int) -> Int? {
        guard holding && !menu && naming.isEmpty else { return nil }
        let n = i - firstInSight + 1
        return (1...Self.rows).contains(n) ? n : nil
    }

    /// What there is to say below everything else, and whether it is that something went wrong.
    public var saying: (text: String, bad: Bool) {
        switch page {
        case .settings: (settingsProblem, true)
        case .appearance: (saveProblem, true)
        case .setup, .pick: ([hotkeyProblem, lost ? "Cue couldn't read this folder. Choose it again to allow that." : "", reposRefused ? Self.used : "", saveProblem].first { !$0.isEmpty } ?? "", true)
        case .yours: (launchProblem.isEmpty ? saveProblem : launchProblem, true)
        default: launchProblem.isEmpty ? (note, false) : (launchProblem, true)
        }
    }

    /// Whether the page is a list below the search field. The settings and your apps are too.
    public var listed: Bool { [.search, .settings, .appearance, .setup, .pick, .yours].contains(page) }

    /// How high the window is with a list in it: as high as what is in sight, with room for one line when there is nothing.
    /// The other pages are as high as what is on them.
    public var listHeight: CGFloat {
        let list = switch page {
        case .settings, .appearance, .setup, .pick: settings.reduce(Self.foot) { $0 + Self.settingRow + (part($1).isEmpty ? 0 : Self.head) }
        case .yours: ownView
        default: pinned + view
        }
        return Self.top + max(Self.row + Self.foot, list) + (saying.text.isEmpty ? 0 : Self.said)
    }

    /// The selected app, or repo, or nil when what is selected is neither.
    public var target: App? { app(selected) }

    /// Looks for the apps on this Mac again, and has their colours worked out before they are needed.
    func findApps() {
        apps = Apps.sorted(Apps.scan(home: home, files: files).map { a in
            mac.learnColor(a.path)
            let name = mac.appName(a.path)
            return name.isEmpty || name == a.name ? a : App(name: name, path: a.path, file: a.name)
        } + [.repos])
        live = mac.running(among: apps.map(\.path))
    }

    func refilter() {
        menu = false
        favorites = 0
        recent = 0
        selected = 0
        offset = 0
        tool = 0
        if inside { listRepos(); return }
        if !naming.isEmpty {
            // Only the app that is getting an alias.
            found = find(naming).map { [.app($0)] } ?? []
            return
        }
        // What isn't an app is found by typing, and isn't there to browse.
        found = query.trimmed.isEmpty ? everything().map(Row.app) : rows(sift(Apps.search(apps, query), in: apps))
    }

    var shownFavorites: [Int] { prefs.favorites.filter { !hidden($0) }.compactMap(find) }

    /// Every app: the favorites, then the last few opened, then the others by name.
    private func everything() -> [Int] {
        var first = shownFavorites
        favorites = first.count
        for i in prefs.recent.compactMap(find) where recent < Self.mostRecent && !first.contains(i) && !hidden(apps[i].path) {
            first.append(i)
            recent += 1
        }
        return first + apps.indices.filter { !first.contains($0) && !hidden(apps[$0].path) }
    }

    /// Puts the app whose alias was typed first. One whose alias is still being typed comes after the apps whose
    /// name starts that way, so that it doesn't take their place. Hidden apps need their whole name or alias.
    func sift(_ matches: [Int], in apps: [App]) -> [Int] {
        func find(_ path: String) -> Int? { apps.firstIndex { $0.path == path } }
        var out = prefs.aliases.filter { Apps.same($0.name, query) }.compactMap { find($0.path) }
        var rest: [Int] = []
        for i in matches {
            let app = apps[i]
            if out.contains(i) || (hidden(app.path) && !Apps.named(app, query)) { continue }
            if starts(app) { out.append(i) } else { rest.append(i) }
        }
        for a in prefs.aliases where Apps.starts(a.name, query) && !hidden(a.path) {
            if let i = find(a.path), !out.contains(i) { out.append(i) }
        }
        return out + rest.filter { !out.contains($0) }
    }

    /// Makes the list again, with the same row selected.
    func refresh() {
        let was = selected, path = app(selected)?.path
        refilter()
        selected = max(0, min(was, found.count - 1))
        if let path { select(path) } else { intoSight() }
    }

    /// Selects the app at `path` if it is in the list, and brings it into sight.
    func select(_ path: String) {
        if let n = found.indices.first(where: { app($0)?.path == path }) { selected = n }
        intoSight()
    }

    /// Remembers that an app was opened, for the next time Cue is.
    func remember(_ path: String) {
        var recent = [path]
        // Favorites aren't shown among the recent apps, so they don't take the place of one.
        var count = favorite(path) ? 0 : 1
        for p in prefs.recent where p != path {
            if favorite(p) { recent.append(p) } else if count < Self.mostRecent { recent.append(p); count += 1 }
        }
        prefs.recent = recent
        save()
    }

    /// Moves the selection, and the list with it when it would go out of sight.
    func step(_ by: Int) {
        guard !found.isEmpty else { return }
        let last = found.count - 1, to = selected + by
        // One step past either end goes round to the other; a longer jump stops there.
        selected = to < 0 ? (by == -1 ? last : 0) : to > last ? (by == 1 ? 0 : last) : to
        intoSight()
    }

    /// Selects the first app of the next part of the list, or of the one before, and brings that part to the top.
    func jump(_ by: Int) {
        let starts = found.indices.filter(headed)
        guard let now = starts.lastIndex(where: { $0 <= selected }) else { return }
        selected = starts[(now + by + starts.count) % starts.count]
        offset = min(above(selected) + (lined(selected) ? Self.head : 0), total - view)
    }

    private func intoSight() {
        guard found.indices.contains(selected) else { return }
        // The name of its part is above the list, so the line needn't be in sight.
        let top = above(selected) + (lined(selected) ? Self.head : 0), end = above(selected + 1)
        offset = Self.sight(top, end, offset, view, total)
    }

    /// How far down to scroll a list to have what is from `top` to `end` in sight, clear of the edge that fades.
    static func sight(_ top: CGFloat, _ end: CGFloat, _ offset: CGFloat, _ view: CGFloat, _ total: CGFloat) -> CGFloat {
        let end = min(total, end + fade)
        return top < offset ? top : end > offset + view ? end - view : offset
    }
}
