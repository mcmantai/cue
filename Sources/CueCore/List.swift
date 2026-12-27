import CoreGraphics

/// The list of apps: what is in it, which one is selected, and how high the window is around it.
extension Launcher {
    public static let width: CGFloat = 680
    /// The search field's part of the window.
    public static let top: CGFloat = 66
    /// The settings and the update page are always this high, and the search is with a full list.
    public static let height: CGFloat = 472
    public static let row: CGFloat = 44
    /// The line that says "Favorites", "Recent" or "All apps", above the first app it is about. Two take the place of one app.
    public static let head: CGFloat = row / 2
    /// The search without its list: the field, the footer, the lines and the space around the list.
    private static let edges: CGFloat = top + 54
    /// The most apps in sight.
    static let rows = 8
    /// How many of the apps opened lately are remembered.
    static let mostRecent = 5

    /// Whether app `i` in the list has a line above it that starts a part of the list.
    public func headed(_ i: Int) -> Bool {
        let first = favorites + recent
        return first > 0 && (i == 0 || i == favorites || i == first)
    }

    /// The name of the part of the list that starts at app `i`.
    public func part(_ i: Int) -> String { i < favorites ? "Favorites" : i < favorites + recent ? "Recent" : "All apps" }

    public func rowHeight(_ i: Int) -> CGFloat { headed(i) ? Self.row + Self.head : Self.row }

    /// How far down the list app `i` starts, its line included.
    func above(_ i: Int) -> CGFloat {
        let lines = favorites + recent > 0 ? Set([0, favorites, favorites + recent]).count { $0 < i } : 0
        return CGFloat(i) * Self.row + CGFloat(lines) * Self.head
    }

    /// How high the list is on screen.
    var view: CGFloat { min(above(found.count), CGFloat(Self.rows) * Self.row) }

    /// About how many apps are in sight.
    var inSight: Int { min(found.count, favorites + recent > 0 ? Self.rows - 1 : Self.rows) }

    /// The app that ⌘1 opens: the first with at least half of it in sight.
    var firstInSight: Int { found.indices.first { above($0) + rowHeight($0) - Self.row / 2 >= offset } ?? 0 }

    /// The number that opens app `i` with ⌘, while that is held down.
    public func number(_ i: Int) -> Int? {
        guard holding && !menu && naming.isEmpty else { return nil }
        let n = i - firstInSight + 1
        return (1...Self.rows).contains(n) ? n : nil
    }

    /// How high the window is: the search is as high as the apps in sight, with room for one line when there are none.
    public var windowHeight: CGFloat {
        if page != .search { return Self.height }
        let list = Self.edges + max(Self.row, view)
        return menu ? max(list, menuRoom) : list
    }

    /// The selected app's position in `apps`. The update isn't an app, so there is none for it.
    public var target: Int? {
        guard found.indices.contains(selected), apps[found[selected]].path != Self.updateRow else { return nil }
        return found[selected]
    }

    /// Looks for the apps on this Mac again, and has their colours worked out before they are needed.
    func findApps() {
        apps = Apps.sorted(Apps.scan(home: home, files: files).map { a in
            mac.learnColor(a.path)
            let name = mac.appName(a.path)
            return name.isEmpty || name == a.name ? a : App(name: name, path: a.path, file: a.name)
        })
    }

    func refilter() {
        menu = false
        favorites = 0
        recent = 0
        selected = 0
        offset = 0
        if !naming.isEmpty {
            // Only the app that is getting an alias.
            found = find(naming).map { [$0] } ?? []
            return
        }
        found = Apps.search(apps, query)
        if !query.trimmed.isEmpty { sift(); return }
        // The update is found by typing, and isn't one of the apps to browse. It is always the last.
        if offered { found.removeLast() }
        lead()
    }

    /// Puts the favorites first, then the apps opened lately, the last one first. One that is gone or hidden is passed over.
    private func lead() {
        var order = prefs.favorites.filter { !hidden($0) }.compactMap(find)
        favorites = order.count
        for path in prefs.recent where recent < Self.mostRecent && !hidden(path) {
            if let i = find(path), !order.contains(i) { order.append(i); recent += 1 }
        }
        let first = Set(order)
        found = order + found.filter { !first.contains($0) && !hidden(apps[$0].path) }
    }

    /// Puts the app whose alias was typed first. One whose alias is still being typed comes after the apps whose
    /// name starts that way, so that it doesn't take their place. Hidden apps need their whole name or alias.
    private func sift() {
        var out = prefs.aliases.filter { Apps.same($0.name, query) }.compactMap { find($0.path) }
        var rest: [Int] = []
        for i in found {
            let app = apps[i]
            if out.contains(i) || (hidden(app.path) && !Apps.named(app, query)) { continue }
            if Apps.starts(app.name, query) || Apps.starts(app.file, query) { out.append(i) } else { rest.append(i) }
        }
        for a in prefs.aliases where Apps.starts(a.name, query) && !hidden(a.path) {
            if let i = find(a.path), !out.contains(i) { out.append(i) }
        }
        found = out + rest.filter { !out.contains($0) }
    }

    /// Selects the app at `path` if it is in the list, and brings it into sight.
    func select(_ path: String) {
        if let n = found.firstIndex(where: { apps[$0].path == path }) { selected = n }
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
        guard found.indices.contains(selected) else { return }
        let top = above(selected), end = top + rowHeight(selected)
        if top < offset { offset = top } else if end > offset + view { offset = end - view }
    }
}
