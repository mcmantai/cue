import Foundation

/// A Git repository in the folder the user chose.
public struct Repo: Equatable, Sendable {
    public var name: String
    public var path: String
    /// The folder it is in, when that isn't the chosen one itself, such as "clients".
    public var folder: String
    /// Its page on GitHub, Bitbucket or wherever else it is, if it has one, and what that place is called.
    public var page: URL?
    public var host: String { page.map(Repos.host) ?? "" }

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

/// An app that opens a repo's folder.
public struct Opener: Codable, Equatable, Sendable {
    public var name: String
    /// Its bundle identifier, or where it is when it has none.
    public var id: String

    public init(_ name: String, _ id: String) { self.name = name; self.id = id }

    /// The ones Cue knows. Only those on this Mac are offered, in this order.
    public static let editors = [
        Opener("VS Code", "com.microsoft.VSCode"), Opener("Cursor", "com.todesktop.230313mzl4w4u92"), Opener("Zed", "dev.zed.Zed"),
        Opener("Windsurf", "com.exafunction.windsurf"), Opener("Sublime Text", "com.sublimetext.4"), Opener("Xcode", "com.apple.dt.Xcode"),
    ]
    public static let terminals = [
        Opener("Warp", "dev.warp.Warp-Stable"), Opener("iTerm", "com.googlecode.iterm2"), Opener("Ghostty", "com.mitchellh.ghostty"), Opener("kitty", "net.kovidgoyal.kitty"),
        Opener("Alacritty", "org.alacritty"), Opener("WezTerm", "com.github.wez.wezterm"), Opener("Hyper", "co.zeit.hyper"), terminal,
    ]
    /// The one every Mac has.
    public static let terminal = Opener("Terminal", "com.apple.Terminal")
}

/// The two apps that can be chosen for repos.
public enum Slot: Sendable {
    case editor, terminal
    var known: [Opener] { self == .editor ? Opener.editors : Opener.terminals }
    /// Its line in the settings.
    var line: Setting { self == .editor ? .editor : .terminal }
}

/// What a repo can be opened with, from left to right.
public enum Tool: Sendable { case editor, terminal, web, finder }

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
            if names.contains(".git") && real("\(dir)/.git", files) {
                out.append(Repo(name: last(dir), path: dir, folder: folder, page: page(dir, files)))
                return
            }
            guard deep > 0 else { return }
            let here = dir == root ? "" : folder.isEmpty ? last(dir) : "\(folder)/\(last(dir))"
            for name in names.sorted() where looks(name) {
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

    /// Whether the ".git" in a folder is really one: the folder Git makes, or the file of a second working tree that says where that is.
    private static func real(_ git: String, _ files: Files) -> Bool {
        files.isFolder(git) ? files.exists("\(git)/HEAD") : files.read(git).map { String(decoding: $0.prefix(7), as: UTF8.self) == "gitdir:" } ?? false
    }

    /// How many folders right inside `root` have no repo in them, to say that they are left out.
    public static func others(_ root: String, _ repos: [Repo], files: Files) -> Int {
        if repos.contains(where: { $0.path == root }) { return 0 }
        return (files.list(root) ?? []).filter { name in
            let path = "\(root)/\(name)"
            return looks(name) && files.isFolder(path) && !repos.contains { $0.path == path || $0.path.hasPrefix("\(path)/") }
        }.count
    }

    /// Whether to look in a folder of this name.
    private static func looks(_ name: String) -> Bool { !name.hasPrefix(".") && name != "node_modules" && !name.hasSuffix(".app") }

    /// Where the repository is on the web, from its settings: "origin", or else the first place it has there.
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
            if let page = web(String(line[line.index(after: equals)...]).trimmed) { found.append((remote, page)) }
        }
        return (found.first { $0.remote == "origin" } ?? found.first)?.page
    }

    /// Git hosts by where they are, and what they are called.
    private static let hosts = ["github.com": "GitHub", "bitbucket.org": "Bitbucket", "gitlab.com": "GitLab", "codeberg.org": "Codeberg", "dev.azure.com": "Azure DevOps"]
    /// Other names the same hosts have in an address.
    private static let doors = ["ssh.github.com": "github.com", "altssh.bitbucket.org": "bitbucket.org", "altssh.gitlab.com": "gitlab.com", "ssh.dev.azure.com": "dev.azure.com"]

    /// What the place of a page is called: a host people know, or else the name of the server.
    static func host(_ page: URL) -> String { page.host().map { hosts[$0] ?? $0 } ?? "" }

    /// The page for an address that Git uses, or nil when that isn't on the web. A name or a key in the address is left out.
    static func web(_ address: String) -> URL? {
        let scheme = address.range(of: "://").map { address[..<$0.lowerBound].lowercased() }
        let rest = address.range(of: "://").map { address[$0.upperBound...] } ?? address[...]
        // Without a scheme it is "me@host:path", or else a folder on this Mac.
        guard ["https", "http", "ssh", "git", nil].contains(scheme), let end = rest.firstIndex(where: { $0 == "/" || (scheme == nil && $0 == ":") }),
              scheme != nil || rest[end] == ":" else { return nil }
        let place = rest[..<end].split(separator: "@").last?.split(separator: ":") ?? []
        guard var host = place.first?.lowercased() else { return nil }
        let port = place.count > 1 ? String(place[1]) : ""
        if host.hasPrefix("www.") { host.removeFirst(4) }
        host = doors[host] ?? host
        // Someone with two accounts has names such as "github.com-work" for them.
        if let known = hosts.keys.first(where: { host.hasPrefix("\($0)-") }) { host = known }
        guard host.contains("."), host.first != ".", host.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") }), port.allSatisfy(\.isNumber) else { return nil }

        var path = rest[rest.index(after: end)...]
        while path.hasSuffix("/") { path.removeLast() }
        if path.hasSuffix(".git") { path.removeLast(4) }
        var parts = path.split(separator: "/").map(String.init)
        if host == "dev.azure.com" {
            if parts.count == 4 && parts[0] == "v3" { parts = [parts[1], parts[2], "_git", parts[3]] }
            guard parts.count >= 3, parts.contains("_git") else { return nil }
        } else if hosts[host] != nil && host != "gitlab.com" {
            guard parts.count == 2 else { return nil }
        } else if parts.count == 3 && parts[0] == "scm" || parts.count == 2 && scheme == "ssh" && port == "7999" {
            // Bitbucket on a server of one's own, whose pages are elsewhere.
            parts = ["projects", parts[parts.count - 2], "repos", parts[parts.count - 1]]
        }
        guard parts.count >= 2 else { return nil }
        // The port of a page stays, but that of ssh is for ssh.
        let web = scheme == "http" ? "http" : "https", beside = scheme?.hasPrefix("http") == true && !port.isEmpty ? ":\(port)" : ""
        return URL(string: "\(web)://\(host)\(beside)/\(parts.joined(separator: "/"))")
    }
}

/// The list of repos: what opens it, what is in it and what can be done with one.
extension Launcher {
    /// How many repos there are, once the folder was looked in.
    var countedRepos: String { repos.count == 1 ? "1 repo" : "\(repos.count) repos" }

    /// The editor that Return opens a repo in: the chosen one while it is on this Mac, or else the first that is.
    public var editor: Opener? { editors.first { $0.id == prefs.editor?.id } ?? editors.first }

    /// The terminal: the chosen one while it is on this Mac, or else Apple's.
    public var terminal: Opener { terminals.first { $0.id == prefs.terminal?.id } ?? .terminal }

    /// The apps to choose from: those on this Mac that Cue knows, and the user's own.
    private func offered(_ slot: Slot) -> [Opener] {
        let own = slot == .editor ? prefs.editor : prefs.terminal
        return (slot.known + [own].compactMap { $0 }.filter { o in !slot.known.contains { $0.id == o.id } }).filter(mac.has)
    }
    func findOpeners() {
        editors = offered(.editor)
        terminals = offered(.terminal)
    }

    /// The repo in row `i`, or nil when that is something else.
    public func repo(_ i: Int) -> Repo? {
        guard found.indices.contains(i), case .repo(let n) = found[i] else { return nil }
        return repos[n]
    }

    /// What the selected repo can be opened with.
    public var tools: [Tool] { repo(selected).map(tools) ?? [] }
    func tools(_ p: Repo) -> [Tool] { (editor == nil ? [] : [.editor]) + [.terminal] + (p.page == nil ? [] : [.web]) + [.finder] }

    public func word(_ t: Tool) -> String {
        switch t {
        case .editor: editor?.name ?? ""
        case .terminal: terminal.name
        case .web: repo(selected)?.host ?? ""
        case .finder: "Finder"
        }
    }

    /// Looks for the repos again, out of the way. The answer comes as a message.
    func findRepos() {
        findOpeners()
        if let folder = prefs.folder { mac.findRepos(folder) }
    }

    func gotRepos(_ folder: String, _ all: [Repo]?, others: Int) {
        // Another folder may have been chosen since.
        guard folder == prefs.folder else { return }
        looked = true
        lost = all == nil
        leftOut = others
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
            if t == .web { launchProblem = "Cue found no web page for \(p.name)." }
            return
        }
        launchProblem = "Couldn't open \(p.name) in \(word(t))."
        switch t {
        case .editor: if let editor { mac.open(p.path, in: editor) }
        case .terminal: mac.open(p.path, in: terminal)
        case .web: if let page = p.page { launchProblem = "Couldn't open your browser."; mac.browse(page) }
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
        go(.setup, by: trail.filter { ![.setup, .pick].contains($0) })
        choice = keys ? .reposKeys : .folder
        // The keys are only asked for once there is a folder.
        if keys && path != nil { record(.repos) }
    }

    /// To the list of editors or terminals.
    func openPicker(_ slot: Slot) {
        picking = slot
        findOpeners()
        go(.pick)
        choice = (slot == .editor ? editor : terminal).map(Setting.app) ?? .another
    }

    /// Uses this app from now on.
    private func keep(_ app: Opener) {
        // One that Cue knows has the name it has in the list.
        let app = picking.known.first { $0.id == app.id } ?? app
        if picking == .editor { prefs.editor = app } else { prefs.terminal = app }
        findOpeners()
        save()
    }
    func pickApp(_ app: Opener) {
        keep(app)
        react(.back)
    }

    /// Asks for an app that isn't in the list, as for the folder.
    func askApp() {
        asking = trail
        keysNext = false
        hide()
        mac.chooseApp(picking)
    }

    /// The user chose an app, or none, which leads back to the list.
    func choseApp(_ app: Opener?) {
        let trail = (asking ?? [.search]).filter { ![.setup, .pick].contains($0) }
        asking = nil
        if !shown { show() }
        if let app { keep(app) }
        go(.setup, by: trail)
        choice = picking.line
        if app == nil { openPicker(picking); choice = .another }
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
