import CoreGraphics

/// What the window is showing.
public enum Page: Sendable { case search, settings, appearance, setup, pick, update, notes, yours }

public enum Message: Sendable {
    /// The shortcut was pressed, or that of Repos.
    case toggle
    case toggleRepos
    case hide
    case typed(String)
    case step(Int)
    /// To the next part of the list, or the one before.
    case jump(Int)
    /// Chooses an option of the selected setting: this one, or the one beside it. Among your apps, goes to the next control.
    case choose(Int)
    case turn(Int)
    /// Does what this setting is for.
    case press(Int)
    /// Uses a control of one of your apps.
    case use(Int, Control)
    /// The list was scrolled this far down.
    case scrolled(CGFloat)
    case launch(Int)
    case launchSelected
    /// To the next tool of the selected repo, or the one before. The pointer is over a tool of this result.
    case turnTool(Int)
    case pointTool(Int, Int, CGPoint)
    /// Opens the selected repo with this.
    case useTool(Tool)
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
    /// To the page this one was opened from.
    case back
    case openUpdate
    /// To what is new in this version.
    case openNotes
    /// To the favorites, aliases and hidden apps.
    case openYours
    /// To how Cue looks.
    case openAppearance
    /// To the folder of the repos and the apps they open in.
    case openSetup
    case askFolder
    case forgetFolder
    /// To the editors or the terminals, to choose this one, or to ask for one that isn't there.
    case openPicker(Slot)
    case pickApp(Opener)
    case askApp
    case checkNow
    case watchUpdates
    case update
    case notNow
    /// The Q has pulsed long enough since the launcher was shown for this time.
    case rest(Int)
    case theme(Theme)
    case coloring(Coloring)
    case swatch(Swatch)
    case glow(Bool)
    case solid(Bool)
    case engine(Engine)
    case record
    case recordRepos
    case login
    case loginSettings
    case quit

    // From macOS.
    case themeChanged
    case reopen
    case recorded(Hotkey)
    case recordCancelled
    case openFailed
    /// The user chose this folder for the repos, or none.
    case choseFolder(String?)
    /// The user chose this app for the repos, or none.
    case choseApp(Opener?)
    /// The repos in a folder, or nil when it couldn't be read, and how many other folders are in it.
    case repos(String, [Repo]?, others: Int = 0)
    /// GitHub answered with its newest version and what that says is new.
    case updateChecked(version: String, notes: String)
    case updateFailed(Why)
    case updateInstalled
    /// What the release of this version says, "" when it isn't released, or nil when GitHub couldn't be asked.
    case notes(String?)
}

public enum Key: Equatable, Sendable { case down, up, left, right, pageDown, pageUp, enter, escape, tab, char(Character) }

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
            // What was typed goes first.
            case (.escape, []): return !query.isEmpty ? .typed("") : inside ? .back : .hide
            case (.char(","), .cmd): return .openSettings
            case (.char("k"), .cmd): return .actions
            case (.char("c"), [.cmd, .shift]): return .act(.copyPath)
            case (.down, []): return .step(1)
            case (.up, []): return .step(-1)
            case (.tab, []): return .jump(1)
            case (.tab, .shift): return .jump(-1)
            case (.pageDown, []): return .step(inSight)
            case (.pageUp, []): return .step(-inSight)
            case (.enter, []): return .launchSelected
            case (.enter, .cmd): return .act(.reveal)
            case (.enter, .opt): return inside ? .useTool(.terminal) : nil
            case (.enter, .shift): return inside ? .useTool(.web) : nil
            // Before the first tool, the arrow is for the text again.
            case (.right, []): return tools.isEmpty ? nil : .turnTool(1)
            case (.left, []): return tools.isEmpty || tool == 0 ? nil : .turnTool(-1)
            // For any other app these are for the text.
            case (.down, .opt): return selected < favorites ? .moveFavorite(1) : nil
            case (.up, .opt): return selected < favorites ? .moveFavorite(-1) : nil
            case (.char(let c), .cmd):
                guard let n = c.wholeNumberValue, (1...Self.rows).contains(n) else { return nil }
                return .launch(firstInSight + n - 1)
            default: return nil
            }
        case .settings, .appearance, .setup, .pick:
            switch (key, mods) {
            case (.char(","), .cmd): return .back
            case (.enter, []): return .press(chosen)
            default: return listMessage(key, mods)
            }
        case .yours:
            if !naming.isEmpty { return mods != [] ? nil : key == .escape ? .leaveAlias : key == .enter ? .saveAlias : nil }
            switch (key, mods) {
            case (.enter, []): return .use(owned, control)
            case (.down, .opt): return .moveFavorite(1)
            case (.up, .opt): return .moveFavorite(-1)
            default: return listMessage(key, mods)
            }
        case .update:
            if key == .escape && mods == [] { return .back }
            return key == .enter && mods == [] && work != .installing ? .update : nil
        case .notes: return key == .escape && mods == [] ? .back : nil
        }
    }

    /// What is the same in the settings and in your apps.
    private func listMessage(_ key: Key, _ mods: Mods) -> Message? {
        switch (key, mods) {
        case (.escape, []): filter.isEmpty ? .back : .typed("")
        case (.down, []), (.tab, []): .step(1)
        case (.up, []), (.tab, .shift): .step(-1)
        case (.left, []): .turn(-1)
        case (.right, []): .turn(1)
        default: nil
        }
    }

    private func menuMessage(_ key: Key, _ mods: Mods) -> Message? {
        switch (key, mods) {
        case (.escape, []), (.char("k"), .cmd): .actions
        case (.down, []): .stepAction(1)
        case (.up, []): .stepAction(-1)
        case (.enter, []): .runAction
        case (.enter, .cmd): .act(.reveal)
        case (.enter, .opt): inside ? .act(.terminal) : nil
        case (.enter, .shift): inside ? .act(.web) : nil
        case (.char("c"), [.cmd, .shift]): .act(.copyPath)
        default: nil
        }
    }
}
