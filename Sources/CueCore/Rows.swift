/// What Cue itself can be asked for by typing.
public enum Place: CaseIterable, Sendable { case settings, notes, yours, quit }

/// One line of the list. Most are apps; the others are only there for what was typed.
public enum Row: Equatable, Sendable {
    /// An app, by its position in `apps`.
    case app(Int)
    /// A repo, by its position in `repos`.
    case repo(Int)
    /// Looks for what was typed among the repos.
    case repos
    /// The new version of Cue.
    case update
    /// What a sum comes to.
    case answer(String)
    /// A page of Cue's own, or the way to quit it.
    case cue(Place)
    /// Looks up what was typed on the web.
    case web(Engine)
}

/// What the rows say and do.
extension Launcher {
    /// The app in row `i`, or the repo as one, or nil when that is something else.
    public func app(_ i: Int) -> App? {
        if let repo = repo(i) { return repo.app }
        guard found.indices.contains(i), case .app(let n) = found[i] else { return nil }
        return apps[n]
    }

    public func title(_ row: Row) -> String {
        switch row {
        case .app(let i): apps[i].name
        case .repo(let i): repos[i].name
        case .repos: "Look for “\(query.trimmed)” in Repos"
        case .update: "Update Cue to \(newest)"
        case .answer(let text): text
        case .cue(.settings): "\(name) Settings"
        case .cue(.notes): "What’s new in \(name)"
        case .cue(.yours): "Your apps in \(name)"
        case .cue(.quit): "Quit \(name)"
        case .web(let engine): "Search \(engine.rawValue) for “\(query.trimmed)”"
        }
    }

    /// What Return does with the row, in a word.
    public func verb(_ i: Int) -> String {
        switch found[i] {
        case .app: isOpen(i) ? "Switch" : "Open"
        case .update: "Update"
        case .answer: "Copy"
        case .repo: "Open"
        case .repos: "Show"
        case .cue(let place): place == .quit ? "Quit" : "Open"
        case .web: "Search"
        }
    }

    /// Whether row `i` is an app that is open on this Mac.
    public func isOpen(_ i: Int) -> Bool { app(i).map { live.contains($0.path) } ?? false }

    /// Puts what isn't an app among the apps that match, given best first. An app whose whole name or alias
    /// was typed stays above everything else.
    func rows(_ matches: [Int]) -> [Row] {
        var out = matches.map(Row.app)
        if offered && Apps.matches(updateName, query) {
            // As an app of that name would be: before the ones that only have the letters inside.
            let after = Apps.starts(updateName, query) ? matches.count { starts(apps[$0]) } : out.count
            out.insert(.update, at: after)
        }
        if let answer = Sums.answer(query, decimal: mac.decimal) {
            out.insert(.answer(answer), at: matches.count { exactly(apps[$0]) })
        }
        out += Place.allCases.map(Row.cue).filter { named(title($0)) }
        // Only when there is nothing else to choose.
        if out.isEmpty && findsRepos { out = [.repos] }
        if out.isEmpty && engine != .off { out = [.web(engine)] }
        return out
    }

    /// Whether enough was typed of one of its words to be about Cue, and not about an app that comes up letter by letter.
    private func named(_ title: String) -> Bool {
        query.trimmed.count > 2 && (Apps.starts(title, query) || title.split(separator: " ").contains { Apps.starts(String($0), query) })
    }

    private var updateName: String { title(.update) }
    func starts(_ app: App) -> Bool { Apps.starts(app.name, query) || Apps.starts(app.file, query) }
    private func exactly(_ app: App) -> Bool { Apps.named(app, query) || Apps.same(alias(app.path), query) }

    /// Does what row `i` is for.
    func launch(_ i: Int) {
        guard found.indices.contains(i) && naming.isEmpty else { return }
        switch found[i] {
        case .app(let n):
            let app = apps[n]
            if app.isRepos { enter(); return }
            launchProblem = "Couldn't open \(app.name)."
            mac.open(app.path)
            remember(app.path)
        case .repo:
            selected = i
            let all = tools
            use(all[min(tool, all.count - 1)])
            return
        case .repos: enter(query); return
        case .update: go(.update); return
        case .cue(let place):
            react([.settings: .openSettings, .notes: .openNotes, .yours: .openYours, .quit: .quit][place]!)
            return
        case .answer(let text): mac.copy(text)
        case .web(let engine):
            guard let url = engine.url(query.trimmed) else { return }
            launchProblem = "Couldn't open your browser."
            mac.browse(url)
        }
        hide()
    }
}
