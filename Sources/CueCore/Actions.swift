import CoreGraphics

public enum Action: Sendable { case open, reveal, copyPath, favorite, alias, hide, quit }

/// What else can be done with the selected app: a menu over the launcher, opened with ⌘K.
extension Launcher {
    public static let menuWidth: CGFloat = 244
    public static let menuItem: CGFloat = 32
    public static let menuPad: CGFloat = 6
    /// A line between actions, with the space around it.
    public static let menuGap: CGFloat = 13

    /// What the menu offers, in order. Quit is only there while the app is running, and a hidden app can't be a favorite.
    public var actions: [Action] {
        var out: [Action] = [.open, .reveal, .copyPath]
        if let i = target, !hidden(apps[i].path) { out.append(.favorite) }
        out += [.alias, .hide]
        if running { out.append(.quit) }
        return out
    }

    /// Whether there is a line above action `n`: before what changes the list, and before Quit.
    public func parted(_ n: Int) -> Bool { actions[n] == .quit || (n > 0 && actions[n - 1] == .copyPath) }

    public var menuHeight: CGFloat {
        actions.indices.reduce(Self.menuPad * 2) { $0 + Self.menuItem + (parted($1) ? Self.menuGap : 0) }
    }

    /// Where the menu goes, from the top left of the window: under the selected icon, or beside the selected app's name.
    /// It has a window of its own, so it may reach past this one.
    public var menuPlace: CGPoint {
        if inRow {
            let x = tile(selected).midX - Self.menuWidth / 2
            return CGPoint(x: min(max(x, 8), Self.width - Self.menuWidth - 8), y: Self.top + Self.strip - 4)
        }
        return CGPoint(x: 300, y: Self.top + above(selected + 1) - offset - Self.row + 6)
    }

    public func title(_ a: Action, _ app: App) -> String {
        switch a {
        case .open: running ? "Switch to" : "Open"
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
        case .reveal: ["⌘", "↩"]
        case .copyPath: ["⇧", "⌘", "C"]
        default: []
        }
    }

    func act(_ a: Action) {
        guard let i = target else { return }
        let app = apps[i]
        switch a {
        case .open: launch(selected); return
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
