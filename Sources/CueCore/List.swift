import CoreGraphics

/// The row of icons and the list: what is in them, which app is selected, and how high the window is around them.
extension Launcher {
    public static let width: CGFloat = 680
    /// The search field's part of the window.
    public static let top: CGFloat = 66
    /// The most the window is high.
    public static let height: CGFloat = 472
    public static let row: CGFloat = 44
    /// What a sum comes to is written large.
    public static let answer: CGFloat = row * 2
    /// The line that says "Favorites", "Recent" or "All apps", above the first app it is about.
    public static let head: CGFloat = row / 2
    /// Below the list.
    public static let foot: CGFloat = 10
    /// A line below everything else, that says what was done or went wrong.
    public static let said: CGFloat = 32
    /// The most apps in sight.
    static let rows = 8
    /// How many of the apps opened lately are remembered: enough to fill the row.
    static let mostRecent = 8
    /// How many of them the list has above all apps.
    static let listedRecent = 5

    // MARK: The row of icons

    /// The row's part of the window, with the selected app's name below the icons.
    public static let strip: CGFloat = 130
    /// The most icons in the row, and the most of them that are favorites, so that there is room for what was opened lately.
    static let icons = 8
    static let mostFavorites = 6
    public static let tile = CGSize(width: 76, height: 84)
    /// Between the icons, and what is added to that after the favorites.
    private static let gap: CGFloat = 6
    private static let split: CGFloat = 12

    /// Whether the row of icons is showing, which it is until something is typed.
    public var inRow: Bool { !all && naming.isEmpty && query.trimmed.isEmpty }

    /// Where icon `i` is, from the top left of the row.
    public func tile(_ i: Int) -> CGRect {
        let past = favorites > 0 && i >= favorites
        return CGRect(x: 9 + CGFloat(i) * (Self.tile.width + Self.gap) + (past ? Self.split : 0), y: 0, width: Self.tile.width, height: Self.tile.height)
    }

    // MARK: The list

    /// Whether app `i` in the list has a line above it that starts a part of the list.
    public func headed(_ i: Int) -> Bool {
        let first = favorites + recent
        return all && first > 0 && (i == 0 || i == favorites || i == first)
    }

    /// The name of the part of the list that starts at app `i`.
    public func part(_ i: Int) -> String { i < favorites ? "Favorites" : i < favorites + recent ? "Recent" : "All apps" }

    public func rowHeight(_ i: Int) -> CGFloat {
        if case .answer = found[i] { return Self.answer }
        return headed(i) ? Self.row + Self.head : Self.row
    }

    /// How far down the list app `i` starts, its line included.
    public func above(_ i: Int) -> CGFloat { found.indices.prefix(i).reduce(0) { $0 + rowHeight($1) } }

    /// How high the list is on screen.
    var view: CGFloat { min(above(found.count), CGFloat(Self.rows) * Self.row) }

    /// About how many apps are in sight.
    var inSight: Int { min(found.count, all && favorites + recent > 0 ? Self.rows - 1 : Self.rows) }

    /// The app that ⌘1 opens: the first with at least half of it in sight.
    var firstInSight: Int {
        if inRow { return 0 }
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
    public var saying: (text: String, bad: Bool) { launchProblem.isEmpty ? (note, false) : (launchProblem, true) }

    /// How high the window is with the search in it: as high as the icons or the apps in sight, with room for one line when there are none.
    /// The other pages are as high as what is on them.
    public var searchHeight: CGFloat {
        Self.top + (inRow ? Self.strip : max(Self.row, view) + Self.foot) + (saying.text.isEmpty ? 0 : Self.said)
    }

    /// The selected app's position in `apps`, or nil when what is selected isn't an app.
    public var target: Int? {
        guard found.indices.contains(selected), case .app(let i) = found[selected] else { return nil }
        return i
    }

    /// Looks for the apps on this Mac again, and has their colours worked out before they are needed.
    func findApps() {
        apps = Apps.sorted(Apps.scan(home: home, files: files).map { a in
            mac.learnColor(a.path)
            let name = mac.appName(a.path)
            return name.isEmpty || name == a.name ? a : App(name: name, path: a.path, file: a.name)
        })
        live = mac.running(among: apps.map(\.path))
    }

    func refilter() {
        menu = false
        favorites = 0
        recent = 0
        selected = 0
        offset = 0
        if !naming.isEmpty {
            // Only the app that is getting an alias.
            found = find(naming).map { [.app($0)] } ?? []
            return
        }
        // What isn't an app is found by typing, and isn't there to browse.
        found = query.trimmed.isEmpty ? (all ? everything() : lead()).map(Row.app) : rows(sift(Apps.search(apps, query)))
    }

    private var shownFavorites: [Int] { prefs.favorites.filter { !hidden($0) }.compactMap(find) }

    /// The apps in the row of icons: the favorites, then the apps opened lately, the last one first, then the ones that are open.
    /// One that is gone or hidden is passed over.
    private func lead() -> [Int] {
        var order = Array(shownFavorites.prefix(Self.mostFavorites))
        favorites = order.count
        // A favorite there is no room for doesn't come back as an app opened lately.
        let rest = prefs.recent.compactMap(find) + apps.indices.filter { live.contains(apps[$0].path) }
        for i in rest where order.count < Self.icons && !order.contains(i) && !hidden(apps[i].path) && !favorite(apps[i].path) { order.append(i) }
        return order.isEmpty ? Array(apps.indices.filter { !hidden(apps[$0].path) }.prefix(Self.icons)) : order
    }

    /// Every app: the favorites, then the last few opened, then the others by name.
    private func everything() -> [Int] {
        var first = shownFavorites
        favorites = first.count
        for i in prefs.recent.compactMap(find) where recent < Self.listedRecent && !first.contains(i) && !hidden(apps[i].path) {
            first.append(i)
            recent += 1
        }
        return first + apps.indices.filter { !first.contains($0) && !hidden(apps[$0].path) }
    }

    /// Puts the app whose alias was typed first. One whose alias is still being typed comes after the apps whose
    /// name starts that way, so that it doesn't take their place. Hidden apps need their whole name or alias.
    private func sift(_ matches: [Int]) -> [Int] {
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

    private func intoSight() {
        guard found.indices.contains(selected) && !inRow else { return }
        let top = above(selected), end = top + rowHeight(selected)
        if top < offset { offset = top } else if end > offset + view { offset = end - view }
    }
}
