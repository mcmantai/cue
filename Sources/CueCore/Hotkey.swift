/// The shortcut that opens Cue: a key on the keyboard and what is held with it.
public struct Hotkey: Codable, Equatable, Sendable {
    /// The key's position on the keyboard, as macOS numbers them. 49 is Space.
    public var code: UInt32 = 49
    public var mods: Mods = .opt

    public init(code: UInt32 = 49, mods: Mods = .opt) {
        self.code = code
        self.mods = mods
    }

    /// The names of keys that don't type a character.
    private static let names: [UInt32: String] = [
        49: "Space", 36: "↩", 48: "⇥", 51: "⌫", 117: "⌦", 53: "⎋", 76: "⌤",
        123: "←", 124: "→", 125: "↓", 126: "↑", 115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
        101: "F9", 109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15",
        106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
    ]

    /// Delete on its own, which takes a shortcut away while one is recorded.
    static let delete = Hotkey(code: 51, mods: [])

    /// Whether it can be used without getting in the way of typing.
    public var usable: Bool { !mods.isDisjoint(with: [.cmd, .opt, .ctrl]) || Self.names[code]?.hasPrefix("F") == true }

    /// One piece per key, in the order macOS writes them. `typed` is what the layout prints for the key.
    public func pieces(typed: String) -> [String] {
        var out: [String] = []
        if mods.contains(.ctrl) { out.append("⌃") }
        if mods.contains(.opt) { out.append("⌥") }
        if mods.contains(.shift) { out.append("⇧") }
        if mods.contains(.cmd) { out.append("⌘") }
        out.append(Self.names[code] ?? (typed.isEmpty ? "Key \(code)" : typed))
        return out
    }
}

/// What is held with a key. The numbers are in the settings file.
public struct Mods: OptionSet, Codable, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }

    public static let cmd = Mods(rawValue: 1)
    public static let shift = Mods(rawValue: 2)
    public static let opt = Mods(rawValue: 4)
    public static let ctrl = Mods(rawValue: 8)
}

/// What a shortcut opens: Cue with the apps, or with the repos.
public enum Opens: UInt32, Sendable { case cue = 1, repos }
