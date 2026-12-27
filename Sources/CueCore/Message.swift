import CoreGraphics

/// What the window is showing.
public enum Page: Sendable { case search, settings, update, notes, hidden }

public enum Message: Sendable {
    /// The shortcut was pressed.
    case toggle
    case hide
    case typed(String)
    case step(Int)
    /// Lists every app, or goes back to the row of icons.
    case showAll(Bool)
    /// The list was scrolled this far down.
    case scrolled(CGFloat)
    case launch(Int)
    case launchSelected
    /// ⌘ is held down, or no longer.
    case holding(Bool)
    /// Moves the selected favorite this far down among the favorites.
    case moveFavorite(Int)
    /// The pointer is over a result, or over an action, at this place in the window.
    case point(Int, CGPoint)
    case pointAction(Int, CGPoint)
    /// Opens or closes the actions for the selected app.
    case actions
    /// Opens them for this result, which was clicked with the other button.
    case actionsFor(Int)
    case stepAction(Int)
    case runAction
    case act(Action)
    /// Keeps the alias that was typed, or doesn't.
    case saveAlias
    case leaveAlias
    case focus(Bool)
    case openSettings
    /// To the search, from another page.
    case back
    case openUpdate
    /// To what is new in this version.
    case openNotes
    /// To the hidden apps, and one of them back to the list.
    case openHidden
    case unhide(Int)
    case checkNow
    case watchUpdates
    case update
    case notNow
    /// The Q has pulsed long enough since the launcher was shown for this time.
    case rest(Int)
    case theme(Theme)
    case engine(Engine)
    case record
    case login
    case loginSettings
    case quit

    // From macOS.
    case themeChanged
    case reopen
    case recorded(Hotkey)
    case recordCancelled
    case openFailed
    /// GitHub answered with its newest version and what that says is new.
    case updateChecked(version: String, notes: String)
    case updateFailed(Why)
    case updateInstalled
    /// What the release of this version says, "" when it isn't released, or nil when GitHub couldn't be asked.
    case notes(String?)
}

public enum Key: Equatable, Sendable { case down, up, left, right, pageDown, pageUp, enter, escape, char(Character) }

extension Launcher {
    /// What a key does on the page that is showing, or nil when it is for typing.
    public func message(for key: Key, _ mods: Mods = []) -> Message? {
        // What closes a window, or hides an app, puts Cue away on every page.
        if mods == .cmd && (key == .char("w") || key == .char("h")) { return .hide }
        switch page {
        case .search:
            if menu { return menuMessage(key, mods) }
            if !naming.isEmpty {
                switch (key, mods) {
                case (.escape, []): return .leaveAlias
                case (.enter, []): return .saveAlias
                default: return nil
                }
            }
            switch (key, mods) {
            case (.escape, []): return all ? .showAll(false) : .hide
            // The icons are beside each other, and every app is below them.
            case (.right, []) where inRow: return .step(1)
            case (.left, []) where inRow: return .step(-1)
            case (.right, .opt) where inRow: return selected < favorites ? .moveFavorite(1) : nil
            case (.left, .opt) where inRow: return selected < favorites ? .moveFavorite(-1) : nil
            case (.down, []) where inRow: return .showAll(true)
            case (_, _) where inRow && [.up, .down, .pageUp, .pageDown].contains(key): return nil
            case (.up, []) where all && selected == 0: return .showAll(false)
            case (.char(","), .cmd): return .openSettings
            case (.char("k"), .cmd): return .actions
            case (.char("c"), [.cmd, .shift]): return .act(.copyPath)
            case (.down, []): return .step(1)
            case (.up, []): return .step(-1)
            case (.pageDown, []): return .step(inSight)
            case (.pageUp, []): return .step(-inSight)
            case (.enter, []): return .launchSelected
            case (.enter, .cmd): return .act(.reveal)
            // For any other app these are for the text.
            case (.down, .opt): return selected < favorites ? .moveFavorite(1) : nil
            case (.up, .opt): return selected < favorites ? .moveFavorite(-1) : nil
            case (.char(let c), .cmd):
                guard let n = c.wholeNumberValue, (1...Self.rows).contains(n) else { return nil }
                return .launch(firstInSight + n - 1)
            default: return nil
            }
        case .settings: return (key == .escape && mods == []) || (key == .char(",") && mods == .cmd) ? .back : nil
        case .update:
            if key == .escape && mods == [] { return work == .installing ? .back : .notNow }
            return key == .enter && mods == [] && work != .installing ? .update : nil
        case .notes, .hidden: return key == .escape && mods == [] ? .openSettings : nil
        }
    }

    private func menuMessage(_ key: Key, _ mods: Mods) -> Message? {
        switch (key, mods) {
        case (.escape, []), (.char("k"), .cmd): .actions
        case (.down, []): .stepAction(1)
        case (.up, []): .stepAction(-1)
        case (.enter, []): .runAction
        case (.enter, .cmd): .act(.reveal)
        case (.char("c"), [.cmd, .shift]): .act(.copyPath)
        default: nil
        }
    }
}
