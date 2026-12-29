import CoreGraphics

public enum Action: Sendable { case open, terminal, github, reveal, copyPath, favorite, alias, hide, quit }

/// What else can be done with the selected app: a menu over the launcher, opened with ⌘K.
extension Launcher {
    public static let menuWidth: CGFloat = 244
    public static let menuItem: CGFloat = 32
    public static let menuPad: CGFloat = 6
    /// A line between actions, with the space around it.
    public static let menuGap: CGFloat = 13

    /// What the menu offers, in order. Quit is only there while the app is running, and a hidden app can't be a favorite.
    public var actions: [Action] {
        guard let app = target else { return [] }
        if let p = repo(selected) {
            return tools(p).map { [.editor: .open, .terminal: .terminal, .github: .github, .finder: .reveal][$0]! } + [.copyPath, .alias, .hide]
        }
        // Repos is only in Cue.
        var out: [Action] = app.isRepos ? [.open] : [.open, .reveal, .copyPath]
        if !hidden(app.path) { out.append(.favorite) }
        out += [.alias, .hide]
        if running { out.append(.quit) }
        return out
    }

    /// Whether there is a line above action `n`: before what changes the list, and before Quit.
    public func parted(_ n: Int) -> Bool { actions[n] == .quit || (n > 0 && [.favorite, .alias].contains(actions[n]) && [.copyPath, .open].contains(actions[n - 1])) }

    public var menuHeight: CGFloat {
        actions.indices.reduce(Self.menuPad * 2) { $0 + Self.menuItem + (parted($1) ? Self.menuGap : 0) }
    }

    /// Where the menu goes, from the top left of the window: beside the selected app's name.
    /// It has a window of its own, so it may reach past this one.
    public var menuPlace: CGPoint {
        CGPoint(x: 300, y: listTop + above(selected + 1) - offset - Self.row + 6)
    }

    public func title(_ a: Action, _ app: App) -> String {
        switch a {
        case .open: repo(selected) != nil ? "Open in \(word(.editor))" : running ? "Switch to" : "Open"
        case .terminal: "Open in Terminal"
        case .github: "Open on GitHub"
        case .reveal: "Show in Finder"
        case .copyPath: "Copy path"
        case .favorite: favorite(app.path) ? "Remove from Favorites" : "Add to Favorites"
        case .alias: alias(app.path).isEmpty ? "Set alias…" : "Change alias…"
        case .hide: hidden(app.path) ? "Unhide" : "Hide"
        case .quit: "Quit \(app.name)"
        }
    }

    public static func keys(_ a: Action) -> [String] {
        switch a {
        case .open: ["↩"]
        case .terminal: ["⌥", "↩"]
        case .github: ["⇧", "↩"]
        case .reveal: ["⌘", "↩"]
        case .copyPath: ["⇧", "⌘", "C"]
        default: []
        }
    }

    func act(_ a: Action) {
        guard let app = target else { return }
        switch a {
        case .open: if inside { use(.editor) } else { launch(selected) }; return
        case .terminal: use(.terminal); return
        case .github: use(.github); return
        case .reveal where inside: use(.finder); return
        case .reveal where app.isRepos, .copyPath where app.isRepos: return
        // These change the list, so Cue stays open to show it.
        case .favorite: turnFavorite(app.path); return
        case .hide: turnHidden(app); return
        case .alias: startNaming(app.path); return
        case .reveal:
            launchProblem = "Couldn't find \(app.name)."
            mac.reveal(app.path)
        case .copyPath: mac.copy(app.path)
        case .quit: mac.quit(app.path)
        }
        hide()
    }
}
