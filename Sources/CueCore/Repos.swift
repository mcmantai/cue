import Foundation

/// A Git repository in the folder the user chose.
public struct Repo: Equatable, Sendable {
    public var name: String
    public var path: String
    /// The folder it is in, from the chosen one on, such as "Code/clients".
    public var folder: String
    /// Its page on GitHub, if it has one.
    public var page: URL?

    /// What it is known by in the list, where its name, alias and hiding work as an app's do.
    var app: App { App(name: name, path: path) }

    /// A colour of its own, as 0xRRGGBB, that stays the same as long as its name does.
    public var color: UInt32 {
        let all: [UInt32] = [0x41a1e2, 0xf5b13d, 0xb382f3, 0xfd6fa0, 0x4cc9c0, 0xf2785c, 0x55c878, 0x8f9bb3]
        return all[Int(name.utf8.reduce(UInt32(5381)) { $0 &* 33 ^ UInt32($1) } % UInt32(all.count))]
    }
}

extension App {
    /// Repos, which is listed as an app and has this for a path. It opens a list of its own.
    /// The path is only a name for it in the settings file.
    public static let repos = App(name: "Repos", path: "cue:projects")
    public var isRepos: Bool { path == Self.repos.path }
}

/// An app that opens a repo's folder. Only those on this Mac are offered.
public enum Editor: String, Codable, CaseIterable, Sendable {
    case code = "VS Code", cursor = "Cursor", zed = "Zed", windsurf = "Windsurf", sublime = "Sublime Text", xcode = "Xcode"
}

/// What a repo can be opened with, from left to right.
public enum Tool: Sendable { case editor, terminal, github, finder }

/// Finding the repos in a folder.
public enum Repos {
    /// How many folders deep to look, and the most folders to look in, so that a very large folder takes no time either.
    private static let depth = 3, most = 3000

    /// Every repository in `root`, by name, or nil when the folder can't be read. `root` may be one itself.
    /// Nothing inside a repository is another repo.
    public static func scan(_ root: String, files: Files) -> [Repo]? {
        guard let first = files.list(root) else { return nil }
        var out: [Repo] = [], left = most
        func look(_ dir: String, _ names: [String], _ folder: String, _ deep: Int) {
            if names.contains(".git") {
                out.append(Repo(name: last(dir), path: dir, folder: folder, page: page(dir, files)))
                return
            }
            guard deep > 0 else { return }
            let here = folder.isEmpty ? last(dir) : "\(folder)/\(last(dir))"
            for name in names.sorted() where !name.hasPrefix(".") && name != "node_modules" && !name.hasSuffix(".app") {
                let path = "\(dir)/\(name)"
                guard left > 0 else { return }
                guard files.isFolder(path) else { continue }
                left -= 1
                if let inside = files.list(path) { look(path, inside, here, deep - 1) }
            }
        }
        look(root, first, "", depth)
        return out.sorted { ($0.name.lowercased(), $0.path) < ($1.name.lowercased(), $1.path) }
    }

    private static func last(_ path: String) -> String { (path as NSString).lastPathComponent }

    /// Where the repository is on GitHub, from its settings: "origin", or else the first place it has there.
    private static func page(_ dir: String, _ files: Files) -> URL? {
        var git = "\(dir)/.git"
        func text(_ path: String) -> String? { files.read(path).map { String(decoding: $0, as: UTF8.self).trimmed } }
        func from(_ base: String, _ path: String) -> String { path.hasPrefix("/") ? path : ("\(base)/\(path)" as NSString).standardizingPath }
        // A second working tree has a file there, that says where the rest is.
        if !files.isFolder(git), let link = text(git), link.hasPrefix("gitdir:") {
            git = from(dir, String(link.dropFirst(7)).trimmed)
            if let common = text("\(git)/commondir") { git = from(git, common) }
        }
        guard let config = text("\(git)/config") else { return nil }
        var remote = "", found: [(remote: String, page: URL)] = []
        for line in config.split(whereSeparator: \.isNewline).map({ String($0).trimmed }) {
            if line.hasPrefix("[") { remote = line.hasPrefix("[remote \"") ? String(line.dropFirst(9).prefix { $0 != "\"" }) : ""; continue }
            guard !remote.isEmpty, let equals = line.firstIndex(of: "="), String(line[..<equals]).trimmed == "url" else { continue }
            if let page = github(String(line[line.index(after: equals)...]).trimmed) { found.append((remote, page)) }
        }
        return (found.first { $0.remote == "origin" } ?? found.first)?.page
    }

    /// The page for an address that Git uses, or nil when that isn't on GitHub. A name or a key in the address is left out.
    static func github(_ address: String) -> URL? {
        var rest = Substring(address)
        if let scheme = rest.range(of: "://") { rest = rest[scheme.upperBound...] }
        guard let end = rest.firstIndex(where: { $0 == "/" || $0 == ":" }) else { return nil }
        let host = rest[..<end].split(separator: "@").last.map { $0.lowercased() } ?? ""
        // Someone with two accounts has names such as "github.com-work" for them.
        var path = rest[rest.index(after: end)...]
        if let at = path.firstIndex(of: "@"), !path[..<at].contains("/") {
            // "name:key@github.com/…", of which the first ":" was in front of the key.
            return github(String(path[path.index(after: at)...]))
        }
        guard host == "github.com" || host.hasPrefix("github.com-") || host == "www.github.com" else { return nil }
        if path.hasSuffix("/") { path = path.dropLast() }
        if path.hasSuffix(".git") { path = path.dropLast(4) }
        // The port of an ssh address.
        var parts = path.split(separator: "/")
        if parts.count == 3 && parts[0].allSatisfy(\.isNumber) { parts.removeFirst() }
        guard parts.count == 2 else { return nil }
        return URL(string: "https://github.com/\(parts[0])/\(parts[1])")
    }
}

/// The list of repos: what opens it, what is in it and what can be done with one.
extension Launcher {
    /// How many repos there are, once the folder was looked in.
    var countedRepos: String { repos.count == 1 ? "1 repo" : "\(repos.count) repos" }

    /// The editor that Return opens a repo in: the chosen one while it is on this Mac, or else the first that is.
    public var editor: Editor? { prefs.editor.flatMap { editors.contains($0) ? $0 : nil } ?? editors.first }

    /// The repo in row `i`, or nil when that is something else.
    public func repo(_ i: Int) -> Repo? {
        guard found.indices.contains(i), case .repo(let n) = found[i] else { return nil }
        return repos[n]
    }

    /// What the selected repo can be opened with.
    public var tools: [Tool] { repo(selected).map(tools) ?? [] }
    func tools(_ p: Repo) -> [Tool] { (editor == nil ? [] : [.editor]) + [.terminal] + (p.page == nil ? [] : [.github]) + [.finder] }

    public func word(_ t: Tool) -> String {
        switch t {
        case .editor: editor?.rawValue ?? ""
        case .terminal: "Terminal"
        case .github: "GitHub"
        case .finder: "Finder"
        }
    }

    /// Looks for the repos again, out of the way. The answer comes as a message.
    func findRepos() {
        editors = mac.editors
        if let folder = prefs.folder { mac.findRepos(folder) }
    }

    func gotRepos(_ folder: String, _ all: [Repo]?) {
        // Another folder may have been chosen since.
        guard folder == prefs.folder else { return }
        looked = true
        lost = all == nil
        let all = all ?? []
        if all == repos { return }
        let was = repo(selected)?.path
        repos = all
        guard page == .search && (inside || !query.trimmed.isEmpty) else { return }
        // What is selected, and an open menu, are about a row that may have moved.
        if inside {
            refilter()
            if let was { select(was) }
        } else if naming.isEmpty { refresh() }
    }

    /// Opens the list of repos, or asks for their folder first.
    func enter(_ text: String = "") {
        guard prefs.folder != nil else {
            go(.setup)
            choice = .folder
            return
        }
        from = (query, app(selected)?.path, offset)
        inside = true
        note = ""
        query = text
        refilter()
    }

    /// Back to the apps, as they were.
    func leave() {
        inside = false
        query = from.query
        note = ""
        launchProblem = ""
        refilter()
        offset = min(from.offset, max(0, total - view))
        if let path = from.path { select(path) }
    }

    /// Opens the selected repo with one of its tools.
    func use(_ t: Tool) {
        guard let p = repo(selected), naming.isEmpty else { return }
        guard tools.contains(t) else {
            if t == .github { launchProblem = "\(p.name) isn't on GitHub." }
            return
        }
        launchProblem = "Couldn't open \(p.name) in \(word(t))."
        switch t {
        case .editor: if let editor { mac.open(p.path, in: editor) }
        case .terminal: mac.openTerminal(p.path)
        case .github: if let page = p.page { launchProblem = "Couldn't open your browser."; mac.browse(page) }
        case .finder: launchProblem = "Couldn't find \(p.name)."; mac.reveal(p.path)
        }
        prefs.lately = ([p.path] + (prefs.lately ?? []).filter { $0 != p.path }).prefix(Self.mostRecent).map { $0 }
        // Repos was used too, as an app is.
        remember(App.repos.path)
        hide()
    }

    /// The repos in the list: the last few opened, then the others by name, or those that match what was typed.
    func listRepos() {
        let all = repos.map(\.app)
        if !naming.isEmpty { found = repos.indices.filter { repos[$0].path == naming }.map(Row.repo); return }
        if !query.trimmed.isEmpty { found = sift(Apps.search(all, query), in: all).map(Row.repo); return }
        let first = (prefs.lately ?? []).compactMap { path in repos.firstIndex { $0.path == path && !hidden(path) } }
        recent = first.count
        found = (first + repos.indices.filter { !first.contains($0) && !hidden(repos[$0].path) }).map(Row.repo)
    }

    /// Whether what was typed finds a repo.
    var findsRepos: Bool {
        let all = repos.map(\.app)
        return prefs.folder != nil && !sift(Apps.search(all, query), in: all).isEmpty
    }

    // MARK: Setting it up

    /// Cue goes out of the way of the window that asks, and comes back with the answer. `thenKeys` when the folder
    /// is asked for on the way to a shortcut.
    func askFolder(thenKeys: Bool = false) {
        asking = trail
        keysNext = thenKeys
        hide()
        mac.chooseFolder(prefs.folder)
    }

    /// The user chose a folder, or none.
    func choseFolder(_ path: String?) {
        let trail = asking ?? [.search], keys = keysNext
        asking = nil
        keysNext = false
        if !shown { show() }
        if let path {
            prefs.folder = path
            // Turning it off hid it.
            setHidden(App.repos.path, false)
            repos = []
            looked = false
            save()
            refilter()
            findRepos()
        }
        // From the list, choosing a folder is on the way to the repos in it.
        if path != nil && !keys && !trail.contains(.settings) {
            if page == .search { select(App.repos.path); enter() }
            return
        }
        go(.setup, by: trail)
        choice = keys ? .reposKeys : .folder
        // The keys are only asked for once there is a folder.
        if keys && path != nil { record(.repos) }
    }

    /// The shortcut of Repos was pressed. It opens Cue with the repos, or puts it away when they are showing.
    func toggleRepos() {
        if shown && inside && page == .search { hide(); return }
        if !shown { show() } else { toSearch() }
        if !inside { enter() }
    }

    /// Forgets the folder and the shortcut, and takes Repos out of the list. What is in the folder stays as it is.
    func forgetFolder() {
        prefs.folder = nil
        prefs.lately = nil
        prefs.reposHotkey = nil
        nameHotkeys()
        repos = []
        looked = false
        lost = false
        inside = false
        setHidden(App.repos.path, true)
        save()
        react(.back)
        refilter()
    }

    /// The chosen folder, as people write it.
    var folderName: String {
        guard let folder = prefs.folder else { return "" }
        return folder == home || folder.hasPrefix("\(home)/") ? "~\(folder.dropFirst(home.count))" : folder
    }
}
