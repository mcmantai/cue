import Foundation

public enum Theme: String, Codable, CaseIterable, Sendable { case system = "System", light = "Light", dark = "Dark" }

/// Where Cue's colour comes from.
public enum Coloring: String, Codable, CaseIterable, Sendable { case app = "From the app", one = "One color", none = "None" }

/// The colours to choose from, light enough for black text. That of the Mac is only known to macOS.
public enum Swatch: String, Codable, CaseIterable, Sendable {
    case mac = "Mac accent", red = "Red", orange = "Orange", yellow = "Yellow", green = "Green", teal = "Teal", blue = "Blue", purple = "Purple", pink = "Pink"

    var hex: UInt32? {
        switch self {
        case .mac: nil
        case .red: 0xff7a70
        case .orange: 0xff8c38
        case .yellow: 0xf0c040
        case .green: 0x5fcf6e
        case .teal: 0x4cc9c0
        case .blue: 0x5aa9ff
        case .purple: 0xb48cff
        case .pink: 0xff7fb6
        }
    }
}

/// A name of the user's own for the app at `path`.
public struct Alias: Codable, Equatable, Sendable {
    public var name: String
    public var path: String
}

/// What the user has chosen, in one file. Launch at login isn't here: macOS keeps that itself.
/// The file is the one that the versions written in Blood used.
public struct Prefs: Codable, Equatable, Sendable {
    public var hotkey = Hotkey()
    public var theme = Theme.system
    /// Whether to look for new versions of Cue once a day.
    public var updates = true
    /// The version the user said "Not now" to.
    public var skipped = ""
    /// Where the apps last opened with Cue are, the last one first.
    public var recent: [String] = []
    /// Where the favorites are, in the order they are listed, and the apps that are left out of the list.
    public var favorites: [String] = []
    public var hidden: [String] = []
    public var aliases: [Alias] = []
    /// Where to search the web, once that was chosen. Until then it isn't in the file, which stays as earlier versions know it.
    public var engine: Engine?
    /// How Cue looks, each once it was chosen, like the engine.
    public var coloring: Coloring?
    public var swatch: Swatch?
    public var glow: Bool?
    public var solid: Bool?
    /// The folder with the repos, the apps they open in, once those were chosen, and where the last few opened are.
    public var folder: String?
    public var editor: Opener?
    public var terminal: Opener?
    public var lately: [String]?
    /// The shortcut that opens Cue with the repos, once there is one.
    public var reposHotkey: Hotkey?

    /// Up to 0.3.1 "editor" was only a name, and those versions can't read anything else there.
    private enum CodingKeys: String, CodingKey {
        case hotkey, theme, updates, skipped, recent, favorites, hidden, aliases, engine, folder, lately, reposHotkey, coloring, swatch, glow, solid
        case editor = "editorApp", terminal = "terminalApp"
    }
    private enum OldKeys: String, CodingKey { case editor }

    /// What Cue starts with. Cue Dev has another shortcut, so that both can run at once.
    public init(dev: Bool = false) { if dev { hotkey.mods = [.ctrl, .opt] } }

    /// A setting that an older version didn't have yet gets its default.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hotkey = try c.decodeIfPresent(Hotkey.self, forKey: .hotkey) ?? hotkey
        theme = try c.decodeIfPresent(Theme.self, forKey: .theme) ?? theme
        updates = try c.decodeIfPresent(Bool.self, forKey: .updates) ?? updates
        skipped = try c.decodeIfPresent(String.self, forKey: .skipped) ?? skipped
        recent = try c.decodeIfPresent([String].self, forKey: .recent) ?? recent
        favorites = try c.decodeIfPresent([String].self, forKey: .favorites) ?? favorites
        hidden = try c.decodeIfPresent([String].self, forKey: .hidden) ?? hidden
        aliases = try c.decodeIfPresent([Alias].self, forKey: .aliases) ?? aliases
        engine = try c.decodeIfPresent(Engine.self, forKey: .engine)
        coloring = try c.decodeIfPresent(Coloring.self, forKey: .coloring)
        swatch = try c.decodeIfPresent(Swatch.self, forKey: .swatch)
        glow = try c.decodeIfPresent(Bool.self, forKey: .glow)
        solid = try c.decodeIfPresent(Bool.self, forKey: .solid)
        folder = try c.decodeIfPresent(String.self, forKey: .folder)
        editor = try c.decodeIfPresent(Opener.self, forKey: .editor)
        if editor == nil, let name = try decoder.container(keyedBy: OldKeys.self).decodeIfPresent(String.self, forKey: .editor) { editor = Opener.editors.first { $0.name == name } }
        terminal = try c.decodeIfPresent(Opener.self, forKey: .terminal)
        lately = try c.decodeIfPresent([String].self, forKey: .lately)
        reposHotkey = try c.decodeIfPresent(Hotkey.self, forKey: .reposHotkey)
    }

    // Named after the bundle, since another program on the Mac may well be called Cue.
    // Cue Dev has a folder of its own, so that trying things out leaves the user's settings alone.
    private static func folder(_ home: String, _ dev: Bool) -> String { "\(home)/Library/Application Support/app.cue.launcher\(dev ? ".dev" : "")" }

    /// What was saved, or the defaults. A file that can't be read is set aside, not overwritten.
    public static func load(home: String, dev: Bool = false, files: Files) -> Prefs {
        guard let data = files.read("\(folder(home, dev))/settings.json") else { return Prefs(dev: dev) }
        if let p = try? JSONDecoder().decode(Prefs.self, from: data), p.hotkey.usable { return p }
        _ = files.write(data, to: "\(folder(home, dev))/settings.unreadable.json")
        return Prefs(dev: dev)
    }

    /// False when it couldn't be written.
    public func save(home: String, dev: Bool = false, files: Files) -> Bool {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(self) else { return false }
        return files.write(data, to: "\(Self.folder(home, dev))/settings.json")
    }
}
