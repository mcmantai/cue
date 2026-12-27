public enum Work: Sendable { case idle, checking, installing }

public enum Reading: Sendable { case not, loading, done, failed }

/// New versions of Cue: hearing of one, offering it, and saying what went wrong.
extension Launcher {
    /// How long the Q pulses after the launcher opens, in seconds: three times.
    public static let pulse = 1.8
    static let pulses = pulse * 3

    /// Whether typing "update" finds a new version.
    var offered: Bool { !newest.isEmpty }

    /// Whether to show that there is a new version that the user hasn't said no to.
    public var hinting: Bool { !newest.isEmpty && (newest != prefs.skipped || work == .installing) }

    /// GitHub answered: remembers the version if it is newer.
    func checked(_ found: String, _ body: String) {
        work = .idle
        updateProblem = ""
        newest = Release.newer(found, than: version) ? found : ""
        notes = newest.isEmpty ? [] : Release.read(body)
        upToDate = asked && newest.isEmpty
        asked = false
        // A release that was taken back may still be among the results.
        if !offered && self.found.contains(.update) { refilter() }
    }

    func updateFailed(_ why: Why) {
        // The daily check fails quietly, such as when the Mac is offline. It will be back.
        if work == .installing || asked {
            updateProblem = switch why {
            case .network: "Couldn't reach GitHub. Check your connection and try again."
            case .untrusted: "The download wasn't a genuine copy of Cue, so it wasn't installed."
            case .system: "Cue \(newest) needs a newer macOS. You still have \(version)."
            case .place: "Move Cue to your Applications folder, open it from there and try again."
            case .install: "Couldn't install the update. You still have \(version)."
            }
        }
        work = .idle
        asked = false
    }
}
