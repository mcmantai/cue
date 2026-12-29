/// What the user has made of an app: a favorite, hidden, or found by a name of their own.
extension Launcher {
    /// The most characters in an alias, so that it leaves room for the app's name.
    private static let longest = 20

    public func favorite(_ path: String) -> Bool { prefs.favorites.contains(path) }

    public func hidden(_ path: String) -> Bool { prefs.hidden.contains(path) }

    /// The app's alias, or "".
    public func alias(_ path: String) -> String { prefs.aliases.first { $0.path == path }?.name ?? "" }

    /// The position in `apps` of the app at `path`, if it is still there.
    func find(_ path: String) -> Int? { apps.firstIndex { $0.path == path } }

    /// Saves the choice and says what it did, or that it couldn't be saved.
    private func settle(_ said: String) {
        save()
        note = said
        launchProblem = saveProblem
    }

    func turnFavorite(_ path: String) {
        let on = favorite(path)
        setFavorite(path, !on)
        refilter()
        settle(on ? "Removed from Favorites" : "Added to Favorites")
        select(path)
    }

    /// Changes places with the favorite beside it. One whose app is gone keeps its place.
    func moveFavorite(_ by: Int) {
        let to = selected + by
        guard selected < favorites && (0..<favorites).contains(to), let a = app(selected), let b = app(to) else { return }
        swapFavorites(a.path, b.path)
        settle("")
        found.swapAt(selected, to)
        step(by)
    }

    func swapFavorites(_ a: String, _ b: String) {
        guard let i = prefs.favorites.firstIndex(of: a), let j = prefs.favorites.firstIndex(of: b) else { return }
        prefs.favorites.swapAt(i, j)
    }

    func setFavorite(_ path: String, _ on: Bool) {
        prefs.favorites.removeAll { $0 == path }
        if on {
            prefs.favorites.append(path)
            prefs.hidden.removeAll { $0 == path }
        }
    }

    func setHidden(_ path: String, _ on: Bool) {
        prefs.hidden.removeAll { $0 == path }
        if on {
            prefs.hidden.append(path)
            prefs.favorites.removeAll { $0 == path }
        }
    }

    /// A hidden app stops being a favorite. Its alias still finds it, as its full name does.
    func turnHidden(_ app: App) {
        let on = hidden(app.path)
        setHidden(app.path, !on)
        settle(on ? "\(app.name) is back in the list" : "\(app.name) is hidden. \(inside ? "Its full name still finds it." : "You can bring it back in Settings.")")
        refilter()
        if on { select(app.path) }
    }

    /// What the alias being typed is for.
    public var aboutAlias: String { target.map { "Alias for \($0.name)" } ?? "Alias" }

    /// Turns the search field into the place to type the app's alias. Among your apps, that is beside its name.
    func startNaming(_ path: String) {
        naming = path
        draft = alias(path)
        note = ""
        launchProblem = ""
        if page == .search { refilter() }
    }

    /// Back to the search, with the app selected.
    func stopNaming() {
        if naming.isEmpty { return }
        let path = naming
        naming = ""
        draft = ""
        launchProblem = ""
        if page != .search { return }
        refilter()
        select(path)
    }

    /// Gives the app the alias that was typed, or takes its alias away when nothing was. An alias belongs to one app.
    /// One that can't be used is said to be, and stays to be changed.
    func saveAlias() {
        let path = naming, name = draft.trimmed
        let had = !alias(path).isEmpty
        let all = inside ? repos.map(\.app) : apps
        func find(_ path: String) -> Int? { all.firstIndex { $0.path == path } }
        if name.unicodeScalars.count > Self.longest { launchProblem = "An alias can have up to \(Self.longest) characters."; return }
        var aliases = prefs.aliases.filter { $0.path != path }
        if !name.isEmpty {
            if let i = aliases.first(where: { Apps.same($0.name, name) && find($0.path) != nil }).flatMap({ find($0.path) }) {
                launchProblem = "“\(name)” already opens \(all[i].name)."
                return
            }
            // One whose app is gone is free. Repos have aliases of their own, which may be the same as an app's.
            let others = inside ? apps : repos.map(\.app)
            aliases.removeAll { a in Apps.same(a.name, name) && !others.contains { $0.path == a.path } }
            aliases.append(Alias(name: name, path: path))
        }
        prefs.aliases = aliases
        if page == .yours {
            stopNaming()
            keep(path)
            return
        }
        query = ""
        stopNaming()
        let app = find(path).map { all[$0].name } ?? "it"
        if !name.isEmpty { settle("“\(name)” now opens \(app)") } else if had { settle("Alias removed") }
    }
}
