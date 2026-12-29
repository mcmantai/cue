import CoreGraphics

/// The lines of the settings, in order.
public enum Setting: CaseIterable, Sendable { case shortcut, theme, login, web, yours, repos, updates, notes, quit
    // These are on a page of their own, which Repos opens.
    case folder, editor, reposKeys, forget

    static let setup: [Setting] = [.folder, .editor, .reposKeys, .forget], main = allCases.filter { !setup.contains($0) }
}

/// The settings: a list like that of the apps, of which one is selected and can be changed.
extension Launcher {
    public static let settingRow: CGFloat = 42

    /// What this copy is called.
    public var name: String { dev ? "Cue Dev" : "Cue" }

    /// The settings that match what was typed. All of them when that is nothing.
    public var settings: [Setting] {
        let q = filter.trimmed
        let all = page != .setup ? Setting.main : prefs.folder == nil ? [.folder, .reposKeys] : Setting.setup.filter { $0 != .editor || !editors.isEmpty }
        if q.isEmpty { return all }
        return all.filter { s in Apps.matches(title(s), q) || Self.words(s).contains { Apps.starts($0, q) } }
    }

    /// Where the selected setting is among them.
    public var chosen: Int { settings.firstIndex(of: choice) ?? 0 }

    public func title(_ s: Setting) -> String {
        switch s {
        case .shortcut, .reposKeys: "Shortcut"
        case .theme: "Theme"
        case .login: "Open at login"
        case .web: "Web search"
        case .yours: "Your apps"
        case .repos: "Repos"
        case .folder: "Folder"
        case .editor: "Open in"
        case .forget: "Turn off"
        case .updates: "Updates"
        case .notes: "What’s new"
        case .quit: "Quit \(name)"
        }
    }

    /// What else finds it.
    private static func words(_ s: Setting) -> [String] {
        switch s {
        case .shortcut, .reposKeys: ["keys", "hotkey"]
        case .theme: Theme.allCases.map(\.rawValue) + ["look", "appearance"]
        case .login: ["start"]
        case .web: Engine.allCases.filter { $0 != .off }.map(\.rawValue) + ["engine"]
        case .yours: ["favorites", "aliases", "hidden"]
        case .repos: ["git", "repositories", "code", "folder", "editor", "developer", "shortcut", "hotkey"]
        case .editor: Editor.allCases.map(\.rawValue)
        case .updates: ["check", "version"]
        case .notes: ["release notes", "notes", "version"]
        case .quit, .folder, .forget: []
        }
    }

    /// The line above it that starts a part of the settings, or "".
    public func part(_ s: Setting) -> String {
        guard filter.trimmed.isEmpty else { return "" }
        return switch s {
        case .shortcut: "Cue"
        case .web: "Search"
        case .updates: "About"
        default: ""
        }
    }

    /// What it is set to now, in a few words.
    public func value(_ s: Setting) -> String {
        switch s {
        case .shortcut: recorder == .cue ? "Press keys…" : keys.joined(separator: " ")
        case .reposKeys: prefs.folder == nil ? "Needs a folder" : recorder == .repos ? "Press keys…" : reposKeys.isEmpty ? "None" : reposKeys.joined(separator: " ")
        case .theme: prefs.theme.rawValue
        case .login: login == .unavailable ? "Not available" : login == .needsApproval ? "Needs approval" : login == .on ? "On" : "Off"
        case .web: engine.rawValue
        case .yours: changedApps == 0 ? "" : changedApps == 1 ? "1 app" : "\(changedApps) apps"
        case .updates: work == .installing ? "Updating…" : offered ? "\(newest) is ready" : !updatable ? "Not available" : prefs.updates ? "Daily" : "Off"
        case .notes: version
        case .repos: prefs.folder == nil ? "Off" : lost ? "Can't be read" : looked ? countedRepos : ""
        case .folder: folderName
        case .editor: editor?.rawValue ?? ""
        case .quit, .forget: ""
        }
    }

    /// What to know about it, said while it is selected.
    public func note(_ s: Setting) -> String {
        switch s {
        case .shortcut: recorder == .cue ? "Or Esc to keep the old one" : ""
        case .reposKeys: recorder != .repos ? "Opens Cue in Repos" : reposKeys.isEmpty ? "Or Esc for none" : "Esc keeps the old one, ⌫ removes it"
        case .login: login == .unavailable ? "Only when Cue runs as an app" : ""
        case .web: engine == .off ? "Cue only finds apps" : "When nothing else matches"
        case .yours: "Favorites, aliases and hidden apps"
        case .repos: "Git repositories in a folder you choose"
        case .folder: prefs.folder == nil ? "Cue finds the Git repositories inside it" : ""
        case .forget: "Your repos stay where they are"
        case .updates:
            work == .checking ? "Checking…" : work == .installing ? "" : offered ? "\(newest) is ready"
                : !updatable ? "This copy was built on this Mac" : upToDate ? "Cue is up to date" : ""
        case .theme, .notes, .quit, .editor: ""
        }
    }

    /// What it can be, to choose from while it is selected. None when it isn't a choice.
    public func options(_ s: Setting) -> [String] {
        switch s {
        case .theme: Theme.allCases.map(\.rawValue)
        case .login: login == .unavailable ? [] : ["Off", "On"]
        case .web: Engine.allCases.map(\.rawValue)
        case .editor: editors.map(\.rawValue)
        case .updates: updatable && work != .installing ? ["Off", "Daily"] : []
        default: []
        }
    }

    /// Which of them it is.
    public func option(_ s: Setting) -> Int {
        switch s {
        case .theme: Theme.allCases.firstIndex(of: prefs.theme) ?? 0
        case .login: login == .off ? 0 : 1
        case .web: Engine.allCases.firstIndex(of: engine) ?? 0
        case .editor: editors.firstIndex { $0 == editor } ?? 0
        case .updates: prefs.updates ? 1 : 0
        default: 0
        }
    }

    /// What Return does with it, where that isn't choosing the next option.
    public func verb(_ s: Setting) -> String {
        switch s {
        case .shortcut: recorder == .cue ? "" : "Change"
        case .reposKeys: prefs.folder == nil ? "Choose folder" : recorder == .repos ? "" : reposKeys.isEmpty ? "Set" : "Change"
        case .login: login == .needsApproval ? "Open Login Items" : ""
        case .yours: "Show"
        case .repos: prefs.folder == nil ? "Set up" : "Show"
        case .folder: prefs.folder == nil ? "Choose" : "Change"
        case .forget: "Turn off"
        case .updates: work == .checking ? "" : offered ? "See what’s new" : updatable ? "Check now" : ""
        case .notes: "Read"
        case .quit: "Quit"
        case .theme, .web, .editor: ""
        }
    }

    /// What went wrong with a setting.
    var settingsProblem: String {
        [hotkeyProblem, login == .needsApproval ? "Allow Cue under Login Items in System Settings to finish turning this on." : loginProblem, updateProblem, saveProblem]
            .first { !$0.isEmpty } ?? ""
    }

    /// Chooses option `n` of the selected setting.
    func choose(_ n: Int) {
        guard settings.indices.contains(chosen) else { return }
        let s = settings[chosen]
        guard options(s).indices.contains(n) && n != option(s) else { return }
        switch s {
        case .theme: react(.theme(Theme.allCases[n]))
        case .web: react(.engine(Engine.allCases[n]))
        case .editor: react(.editor(editors[n]))
        case .login: react(.login)
        case .updates: react(.watchUpdates)
        default: break
        }
    }

    /// Does what Return does with setting `i`, and selects it.
    func press(_ i: Int) {
        guard settings.indices.contains(i) else { return }
        let s = settings[i]
        // The first click beside the shortcut that is being recorded only puts an end to that.
        if recording && s != .shortcut && s != .reposKeys { react(.recordCancelled); choice = s; return }
        choice = s
        switch s {
        case .shortcut: react(.record)
        case .reposKeys: react(.recordRepos)
        case .yours: react(.openYours)
        case .repos: react(.openSetup)
        case .folder: react(.askFolder)
        case .forget: react(.forgetFolder)
        case .notes: react(.openNotes)
        case .quit: react(.quit)
        case .login where login == .needsApproval: react(.loginSettings)
        case .updates: if offered { react(.openUpdate) } else if updatable { react(.checkNow) }
        case .theme, .web, .login, .editor:
            let all = options(s)
            if !all.isEmpty { choose((option(s) + 1) % all.count) }
        }
    }
}
