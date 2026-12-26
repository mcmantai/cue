import AppKit
import CueCore
import Security

/// Finding, checking and installing new versions of Cue from its GitHub releases. Nothing is
/// downloaded until `install`, which only runs when the user says yes.
final class Updater {
    private static let releases = "https://api.github.com/repos/mcmantai/cue/releases/"
    private static let downloads = "https://github.com/mcmantai/cue/releases/download/"
    /// What the release workflow calls the download. Versions before 0.0.8 look for Cue.zip.
    private static let file = "Cue-macOS26.zip"
    private static let day: TimeInterval = 24 * 60 * 60

    private let send: (Message) -> Void
    private var version = ""
    private var url: URL?
    private var busy = false
    private var timer: Timer?
    /// When GitHub last answered.
    private var checked: Date?

    private let session = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 20
        c.timeoutIntervalForResource = 10 * 60
        return URLSession(configuration: c)
    }()

    init(_ send: @escaping (Message) -> Void) { self.send = send }

    /// Whether this copy can replace itself: only one signed by a developer knows whose updates to trust.
    static var possible: Bool { Bundle.main.bundleIdentifier != nil && team != nil }

    /// Who signed this copy, or nil for one built on this Mac.
    private static let team: String? = {
        var me: SecCode?, code: SecStaticCode?, info: CFDictionary?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me, SecCodeCopyStaticCode(me, [], &code) == errSecSuccess, let code,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess else { return nil }
        return (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
    }()

    private struct Release: Decodable {
        var tag_name: String
        var body: String?
    }

    /// Asks GitHub about the release at `path`. Nil when there is none there.
    private func ask(_ path: String) async throws(Why) -> Release? {
        var request = URLRequest(url: URL(string: Self.releases + path)!)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await session.data(for: request) else { throw .network }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200:
            guard let release = try? JSONDecoder().decode(Release.self, from: data) else { throw .network }
            return release
        case 404: return nil
        default: throw .network
        }
    }

    func check() {
        if busy { return }
        busy = true
        Task {
            let release = try? await ask("latest")
            busy = false
            // Made here, not taken from the answer, so it can only ever be one of Cue's own releases.
            guard let release, release.tag_name.hasPrefix("v"),
                  let name = release.tag_name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
                  let url = URL(string: "\(Self.downloads)\(name)/\(Self.file)") else { send(.updateFailed(.network)); return }
            version = String(release.tag_name.dropFirst())
            self.url = url
            checked = .now
            send(.updateChecked(version: version, notes: release.body ?? ""))
        }
    }

    /// Checks now and then once a day, or stops. Looks at the clock every hour, since a timer set for a
    /// day doesn't count the time the Mac is asleep. A check that fails is tried again an hour later.
    func watch(_ on: Bool) {
        timer?.invalidate()
        timer = nil
        guard on && Self.possible else { return }
        timer = .scheduledTimer(withTimeInterval: 60 * 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkIfDue() }
        }
        timer?.tolerance = 5 * 60
        checkIfDue()
    }

    private func checkIfDue() { if checked.map({ -$0.timeIntervalSinceNow >= Self.day }) ?? true { check() } }

    /// What the release of a version says. Any copy can ask, also one that can't update itself.
    func getNotes(_ version: String) {
        Task {
            // A version that isn't released yet has no notes, which is no failure.
            do throws(Why) { send(.notes(try await ask("tags/v\(version)")?.body ?? "")) } catch { send(.notes(nil)) }
        }
    }

    /// Downloads the version last found and swaps it in. After that Cue should quit.
    func install() {
        if busy { return }
        busy = true
        Task {
            do throws(Why) {
                try await replace()
                busy = false
                send(.updateInstalled)
            } catch {
                busy = false
                send(.updateFailed(error))
            }
        }
    }

    private func replace() async throws(Why) {
        let files = FileManager.default, here = Bundle.main.bundleURL
        guard let team = Self.team, let url else { throw .install }
        // macOS runs an app straight from a download out of a hidden read-only copy.
        guard !here.path.contains("/AppTranslocation/"), files.isWritableFile(atPath: here.path),
              files.isWritableFile(atPath: here.deletingLastPathComponent().path) else { throw .place }
        // On the same disk as this copy, so that swapping them is a single step.
        guard let work = try? files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: here, create: true) else { throw .install }
        defer { try? files.removeItem(at: work) }
        guard let (zip, response) = try? await session.download(from: url) else { throw .network }
        defer { try? files.removeItem(at: zip) }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw .network }
        try await Self.swap(zip, here, work, team, version)
        if !Self.reopenAfterQuit(here) { NSLog("Cue: updated, but it has to be opened by hand") }
    }

    /// Puts the downloaded zip in place of this copy. Off the main thread.
    @concurrent private static func swap(_ zip: URL, _ here: URL, _ work: URL, _ team: String, _ version: String) async throws(Why) {
        guard run("/usr/bin/ditto", ["-x", "-k", zip.path, work.path]) else { throw .untrusted }
        let fresh = work.appending(path: "Cue.app")
        guard trusted(fresh, team, version) else { throw .untrusted }
        guard runs(fresh) else { throw .system }
        do { _ = try FileManager.default.replaceItemAt(here, withItemAt: fresh) } catch {
            NSLog("Cue: update not installed: %@", "\(error)")
            throw .install
        }
    }

    /// Whether `app` is Cue at that version, unaltered, signed by the same developer as this copy, and
    /// notarized by Apple. The version matters: an old release is still signed, and may have known bugs.
    private nonisolated static func trusted(_ app: URL, _ team: String, _ version: String) -> Bool {
        let rule = """
            anchor apple generic and identifier "\(bundleID)" \
            and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists \
            and certificate leaf[subject.OU] = "\(team)" and notarized
            """
        var must: SecRequirement?, code: SecStaticCode?
        var status = SecRequirementCreateWithString(rule as CFString, [], &must)
        if status == errSecSuccess { status = SecStaticCodeCreateWithPath(app as CFURL, [], &code) }
        if status == errSecSuccess, let code, let must {
            status = SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate), must)
        }
        guard status == errSecSuccess, code != nil, must != nil else { NSLog("Cue: update refused: %d", status); return false }
        let info = NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist"))
        return info?["CFBundleShortVersionString"] as? String == version
    }

    /// Whether this macOS is new enough for `app`.
    private nonisolated static func runs(_ app: URL) -> Bool {
        let info = NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist")), os = ProcessInfo.processInfo.operatingSystemVersion
        guard let least = info?["LSMinimumSystemVersion"] as? String else { return true }
        return !CueCore.Release.newer(least, than: "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)")
    }

    private nonisolated static func run(_ tool: String, _ arguments: [String]) -> Bool {
        let task = Process()
        task.executableURL = URL(filePath: tool)
        task.arguments = arguments
        guard (try? task.run()) != nil else { return false }
        task.waitUntilExit()
        return task.terminationStatus == 0
    }

    /// Waits for this copy to quit, then opens the one now in its place.
    private static func reopenAfterQuit(_ app: URL) -> Bool {
        let task = Process()
        task.executableURL = URL(filePath: "/bin/sh")
        task.arguments = ["-c", #"n=0; while kill -0 "$1" 2>/dev/null && [ $n -lt 100 ]; do sleep 0.1; n=$((n+1)); done; exec /usr/bin/open "$2""#,
                          "sh", "\(getpid())", app.path]
        return (try? task.run()) != nil
    }
}
