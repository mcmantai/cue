/// What the user has made of an app: a favorite, hidden, or found by a name of their own.
extension Launcher {
    /// The most characters in an alias, so that it leaves room for the app's name.
    private static let longest = 20

    func favorite(_ path: String) -> Bool { prefs.favorites.contains(path) }

    public func hidden(_ path: String) -> Bool { prefs.hidden.contains(path) }

    /// The positions in `apps` of the hidden apps that are still there.
    public var hiddenApps: [Int] { apps.indices.filter { hidden(apps[$0].path) } }

    /// The app's alias, or "".
    public func alias(_ path: String) -> String { prefs.aliases.first { $0.path == path }?.name ?? "" }

    /// The position in `apps` of the app at `path`, if it is still there.
    func find(_ path: String) -> Int? { apps.firstIndex { $0.path == path } }

    /// Brings back app `i`, from the page that lists the hidden ones.
    func unhide(_ i: Int) {
        guard apps.indices.contains(i) else { return }
        prefs.hidden.removeAll { $0 == apps[i].path }
        save()
        note = ""
        refilter()
    }

    /// Saves the choice and says what it did, or that it couldn't be saved.
    private func settle(_ said: String) {
        save()
        note = said
        launchProblem = saveProblem
    }

    func turnFavorite(_ path: String) {
        let on = favorite(path)
        prefs.favorites.removeAll { $0 == path }
        if !on { prefs.favorites.append(path) }
        refilter()
        settle(on ? "Removed from Favorites" : shownBeyond(path) ? "Added to Favorites. It is under All apps, as the row is full." : "Added to Favorites")
        select(path)
    }

    /// Whether this favorite is one there is no room for in the row of icons.
    private func shownBeyond(_ path: String) -> Bool { prefs.favorites.filter { !hidden($0) && find($0) != nil }.firstIndex(of: path).map { $0 >= Self.mostFavorites } ?? false }

    /// Changes places with the favorite beside it. One whose app is gone keeps its place.
    func moveFavorite(_ by: Int) {
        let to = selected + by
        guard selected < favorites && (0..<favorites).contains(to),
              let a = app(selected).flatMap({ prefs.favorites.firstIndex(of: $0.path) }),
              let b = app(to).flatMap({ prefs.favorites.firstIndex(of: $0.path) }) else { return }
        prefs.favorites.swapAt(a, b)
        settle("")
        found.swapAt(selected, to)
        step(by)
    }

    /// A hidden app stops being a favorite. Its alias still finds it, as its full name does.
    func turnHidden(_ app: App) {
        let on = hidden(app.path)
        prefs.hidden.removeAll { $0 == app.path }
        if !on {
            prefs.hidden.append(app.path)
            prefs.favorites.removeAll { $0 == app.path }
        }
        settle(on ? "\(app.name) is back in the list" : "\(app.name) is hidden. You can bring it back in Settings.")
        refilter()
        if on { select(app.path) }
    }

    /// What the alias being typed is for.
    public var aboutAlias: String { target.map { "Alias for \(apps[$0].name)" } ?? "Alias" }

    /// Turns the search field into the place to type the app's alias.
    func startNaming(_ path: String) {
        naming = path
        draft = alias(path)
        note = ""
        launchProblem = ""
        refilter()
    }

    /// Back to the search, with the app selected.
    func stopNaming() {
        if naming.isEmpty { return }
        let path = naming
        naming = ""
        draft = ""
        launchProblem = ""
        refilter()
        select(path)
    }

    /// Gives the app the alias that was typed, or takes its alias away when nothing was. An alias belongs to one app.
    /// One that can't be used is said to be, and stays to be changed.
    func saveAlias() {
        let path = naming, name = draft.trimmed
        let had = !alias(path).isEmpty
        if name.unicodeScalars.count > Self.longest { launchProblem = "An alias can have up to \(Self.longest) characters."; return }
        var aliases = prefs.aliases.filter { $0.path != path }
        if !name.isEmpty {
            if let i = aliases.first(where: { Apps.same($0.name, name) && find($0.path) != nil }).flatMap({ find($0.path) }) {
                launchProblem = "“\(name)” already opens \(apps[i].name)."
                return
            }
            // One whose app is gone is free.
            aliases.removeAll { Apps.same($0.name, name) }
            aliases.append(Alias(name: name, path: path))
        }
        prefs.aliases = aliases
        query = ""
        stopNaming()
        let app = find(path).map { apps[$0].name } ?? "it"
        if !name.isEmpty { settle("“\(name)” now opens \(app)") } else if had { settle("Alias removed") }
    }
}
