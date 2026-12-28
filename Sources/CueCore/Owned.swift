import CoreGraphics

/// What can be changed about one of your apps, from left to right.
public enum Control: Int, CaseIterable, Sendable { case favorite, alias, hide }

/// The page with your apps: every app that is a favorite, has an alias or is hidden, once. Typing finds the others too.
extension Launcher {
    /// An app by its position in `apps`, and the line above it that starts a part of the list, or "".
    public typealias Owned = (app: Int, part: String)

    /// The apps to show, in order.
    public var yours: [Owned] {
        if !filter.trimmed.isEmpty { return matches().prefix(Self.rows).map { ($0, "") } }
        let favorites = shownFavorites, hidden = apps.indices.filter { self.hidden(apps[$0].path) }
        let named = apps.indices.filter { !favorites.contains($0) && !hidden.contains($0) && !alias(apps[$0].path).isEmpty }
        let out = kept.compactMap(find).filter { !favorites.contains($0) && !hidden.contains($0) && !named.contains($0) }
        return [("Favorites", favorites), ("With an alias", named), ("Hidden", hidden), ("Just taken out", out)].flatMap { name, part in
            part.enumerated().map { ($1, $0 == 0 ? name : "") }
        }
    }

    /// Hidden or not. The one whose alias was typed comes first.
    private func matches() -> [Int] {
        let first = prefs.aliases.filter { Apps.same($0.name, filter) }.compactMap { find($0.path) }
        return first + Apps.search(apps, filter).filter { !first.contains($0) }
    }

    /// How many apps have something changed about them.
    var changedApps: Int {
        apps.count { favorite($0.path) || hidden($0.path) || !alias($0.path).isEmpty }
    }

    /// Where the selected app is among them, and in `apps`.
    public var owned: Int { yours.firstIndex { apps[$0.app].path == own } ?? 0 }
    var ownApp: Int? {
        let all = yours, i = owned
        return all.indices.contains(i) ? all[i].app : nil
    }

    /// How far down the list app `i` starts, its line included.
    public func ownAbove(_ i: Int) -> CGFloat { yours.prefix(i).reduce(0) { $0 + Self.row + ($1.part.isEmpty ? 0 : Self.head) } }
    var ownTotal: CGFloat { ownAbove(yours.count) + Self.foot }
    var ownView: CGFloat { Self.seen(yours.lazy.map { Self.row + ($0.part.isEmpty ? 0 : Self.head) }, ownTotal, room: Self.room) }
    /// How far down the list is scrolled. It may have become shorter since.
    public var ownScroll: CGFloat { min(ownOffset, ownTotal - ownView) }

    /// Finds settings, or apps, by what was typed, and selects the first.
    func sift(for text: String) {
        filter = text
        ownOffset = 0
        if text.trimmed.isEmpty {
            if page == .yours { ownIntoSight() }
            return
        }
        if page == .settings { choice = settings.first ?? choice } else { own = yours.first.map { apps[$0.app].path } ?? "" }
    }

    func stepOwn(_ by: Int) {
        let all = yours
        guard !all.isEmpty else { return }
        own = apps[all[(owned + by + all.count) % all.count].app].path
        ownIntoSight()
    }

    private func ownIntoSight() {
        guard !yours.isEmpty else { return }
        ownOffset = Self.sight(ownAbove(owned), ownAbove(owned + 1), ownScroll, ownView, ownTotal)
    }

    /// Uses a control of app `i`, and selects both.
    func use(_ i: Int, _ c: Control) {
        guard yours.indices.contains(i) else { return }
        let path = apps[yours[i].app].path
        stopNaming()
        own = path
        control = c
        switch c {
        case .favorite: setFavorite(path, !favorite(path))
        case .hide: setHidden(path, !hidden(path))
        case .alias: startNaming(path); return
        }
        keep(path)
    }

    /// Saves what was changed about an app, which stays in the list.
    func keep(_ path: String) {
        if !kept.contains(path) { kept.append(path) }
        save()
        ownIntoSight()
    }

    /// Changes places with the favorite beside it.
    func moveOwn(_ by: Int) {
        let all = shownFavorites
        guard filter.trimmed.isEmpty, let i = ownApp.flatMap(all.firstIndex), all.indices.contains(i + by) else { return }
        own = apps[all[i]].path
        swapFavorites(own, apps[all[i + by]].path)
        save()
        ownIntoSight()
    }
}
