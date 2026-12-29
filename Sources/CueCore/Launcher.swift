import CoreGraphics

/// What Cue is showing, and what each message does to it.
@MainActor public final class Launcher {
    let home: String
    let mac: Mac
    let files: Files
    public let version: String
    /// Whether this is Cue Dev, the copy to try changes in.
    public let dev: Bool
    /// Called after every message, to draw what changed.
    public var changed: () -> Void = {}

    public internal(set) var prefs = Prefs()
    public internal(set) var apps: [App] = []
    /// The rows of the list, best match first.
    public internal(set) var found: [Row] = []
    /// How many of `found`, from the first, are favorites, and how many after those the list has under "Recent".
    public internal(set) var favorites = 0
    var recent = 0
    /// Where the apps are that are open on this Mac, as of when the launcher was shown.
    var live: Set<String> = []
    public internal(set) var query = ""
    public internal(set) var selected = 0 { didSet { if selected != oldValue { tool = 0 } } }
    /// Whether the list is that of the repos, opened from Repos, and what the list of apps was like before:
    /// what was typed, where the selected app is and how far down it was scrolled.
    public internal(set) var inside = false
    var from: (query: String, path: String?, offset: CGFloat) = ("", nil, 0)
    /// The repos in the chosen folder, whether it was looked in yet, and whether it couldn't be read.
    public internal(set) var repos: [Repo] = []
    public internal(set) var looked = false
    public internal(set) var lost = false
    /// How many other folders are in the chosen one.
    var leftOut = 0
    /// The editors and terminals on this Mac, which of the two is being chosen, and which of its tools the selected repo opens with.
    var editors: [Opener] = [], terminals: [Opener] = []
    public internal(set) var picking = Slot.editor
    public internal(set) var tool = 0
    /// Where the user came from to choose a folder or an app, while they do.
    var asking: [Page]?
    /// Whether a shortcut for Repos is what comes after that.
    var keysNext = false
    /// How far down the list is scrolled.
    public internal(set) var offset: CGFloat = 0
    /// The colour Cue has now, as 0xRRGGBB: the selected app's, unless the user chose another. 0 when there is none.
    public internal(set) var accent: UInt32 = 0
    /// Whether the actions are showing, which of them is selected, and whether their app is running.
    public internal(set) var menu = false
    public internal(set) var action = 0
    var running = false
    /// Whether ⌘ is held down, which shows the numbers that open apps.
    public internal(set) var holding = false
    /// Where the pointer was last seen since the launcher was shown.
    private var pointer: CGPoint?
    /// Where the app is that is getting an alias, or "", and what was typed for it.
    public internal(set) var naming = ""
    public internal(set) var draft = ""
    /// What an action just did, said in the launcher.
    public internal(set) var note = ""
    /// Whether the launcher is showing, and whether it has had the keyboard since it was shown.
    public private(set) var shown = false
    private var hadFocus = false
    /// Where the window is when it is at its highest.
    private var place: CGPoint?
    public internal(set) var page = Page.search
    /// The pages it was opened from, the last one last.
    private(set) var trail: [Page] = []
    /// What was typed to find a setting, or one of your apps.
    public internal(set) var filter = ""
    /// The selected setting.
    var choice = Setting.shortcut
    /// In your apps: where the selected one is, which of its controls is, how far down the list is scrolled, and the
    /// ones that were changed there, which stay so that they can be changed back.
    var own = ""
    public internal(set) var control = Control.favorite
    var ownOffset: CGFloat = 0
    var kept: [String] = []
    private var systemDark = true
    /// Which shortcut is being recorded, if one is.
    private(set) var recorder: Opens?
    public var recording: Bool { recorder != nil }
    /// The shortcut, one piece per key, and that of Repos, if it has one.
    public private(set) var keys: [String] = []
    public private(set) var reposKeys: [String] = []
    public private(set) var login = Login.off
    /// Something went wrong, said in the launcher or under the setting it is about.
    public internal(set) var launchProblem = ""
    public private(set) var hotkeyProblem = ""
    public private(set) var loginProblem = ""
    public private(set) var saveProblem = ""
    /// Whether this copy can replace itself, and whether macOS was asked for less motion.
    public internal(set) var updatable = false
    public internal(set) var still = false
    /// How often the launcher was shown, and whether the Q of an update still pulses since the last time.
    private var opened = 0
    private var pulsing = false
    /// Whether macOS was asked for less transparency, which keeps the window solid whatever the user chose here.
    private(set) var reduced = false
    public var opaque: Bool { reduced || prefs.solid == true }
    /// A version newer than this one, or "", and what it says is new.
    public internal(set) var newest = ""
    public internal(set) var notes: [Release.Part] = []
    public internal(set) var work = Work.idle
    /// What the release of this version says, and how far asking GitHub for it is.
    public private(set) var story: [Release.Part] = []
    public private(set) var reading = Reading.not
    /// The user pressed "Check now", so they are told how it went.
    var asked = false
    public internal(set) var upToDate = false
    public internal(set) var updateProblem = ""

    /// The shortcut macOS was last given, and the last one it accepted, to go back to.
    private var bound: Hotkey?
    private var good: Hotkey?
    /// The same for that of Repos, and whether macOS refused the one that was saved.
    private var reposBound: Hotkey?
    private(set) var reposRefused = false

    public init(home: String, version: String, dev: Bool, mac: Mac, files: Files) {
        self.home = home
        self.version = version
        self.dev = dev
        self.mac = mac
        self.files = files
    }

    /// Where to search the web. Google, unless the user chose something else.
    public var engine: Engine { prefs.engine ?? .google }

    /// How Cue looks. Coloured by the selected app, and with a glow, unless the user chose something else.
    public var coloring: Coloring { prefs.coloring ?? .app }
    public var swatch: Swatch { prefs.swatch ?? .mac }
    public var glows: Bool { prefs.glow ?? true }
    public func hex(_ s: Swatch) -> UInt32 { s.hex ?? mac.accent }

    public var dark: Bool {
        switch prefs.theme {
        case .system: systemDark
        case .light: false
        case .dark: true
        }
    }

    /// Whether the Q keeps still. It pulses for a moment after the launcher opens, and while an update is
    /// installed. Never while Cue is hidden: drawing it takes power.
    public var calm: Bool { still || !shown || !(pulsing || work == .installing) }

    /// Reads the settings and gets the shortcut. Started at login, Cue waits out of sight.
    public func start(settings: Bool = false, atLogin: Bool = false) {
        prefs = Prefs.load(home: home, dev: dev, files: files)
        systemDark = mac.systemDark
        updatable = mac.updatable
        still = mac.still
        nameHotkeys()
        mac.watchUpdates(prefs.updates)
        if settings { send(.openSettings) } else if !atLogin { send(.toggle) } else {
            findApps()
            settle()
        }
    }

    public func send(_ message: Message) {
        react(message)
        settle()
    }

    /// What follows from any message.
    private func settle() {
        // The settings say what went wrong, and are the way in while there is no shortcut.
        if !bind() { react(.openSettings) }
        bindRepos()
        if shown { accent = color }
        changed()
    }

    private var color: UInt32 {
        switch coloring {
        case .none: 0
        case .one: hex(swatch)
        case .app: page == .yours ? ownApp.map { mac.iconColor(apps[$0].path) } ?? 0 : repo(selected)?.color ?? target.map { mac.iconColor($0.path) } ?? 0
        }
    }

    // MARK: Messages

    func react(_ message: Message) {
        switch message {
        case .toggle: if shown { hide() } else { show() }
        case .toggleRepos: toggleRepos()
        case .hide: hide()
        case .typed(let text):
            note = ""
            launchProblem = ""
            if !naming.isEmpty { draft = text; return }
            if page != .search { sift(for: text); return }
            query = text
            refilter()
        case .step(let by):
            switch page {
            case .settings, .appearance, .setup, .pick: if !settings.isEmpty { choice = settings[(chosen + by + settings.count) % settings.count] }
            case .yours: stepOwn(by)
            default: step(by)
            }
        case .jump(let by): jump(by)
        case .scrolled(let to):
            if page == .yours { ownOffset = min(max(to, 0), ownTotal - ownView) } else { offset = min(max(to, 0), total - view) }
        case .choose(let n): choose(n)
        case .turn(let by):
            if page == .yours { control = Control(rawValue: control.rawValue + by) ?? control }
            else if settings.indices.contains(chosen) { choose(option(settings[chosen]) + by) }
        case .press(let i): press(i)
        case .use(let i, let c): use(i, c)
        case .launch(let i): launch(i)
        case .launchSelected: launch(selected)
        case .turnTool(let by): tool = min(max(tool + by, 0), max(0, tools.count - 1))
        case .pointTool(let i, let n, let at):
            guard moved(at), !menu, repo(i) != nil else { return }
            selected = i
            if tools.indices.contains(n) { tool = n }
        case .useTool(let t): use(t)
        case .holding(let on): holding = on
        case .moveFavorite(let by): if page == .yours { moveOwn(by) } else { moveFavorite(by) }
        case .point(let i, let at):
            guard moved(at) else { return }
            switch page {
            case .settings, .appearance, .setup, .pick: if !recording && settings.indices.contains(i) { choice = settings[i] }
            case .yours: if naming.isEmpty && yours.indices.contains(i) { own = apps[yours[i].app].path }
            default: if !menu && found.indices.contains(i) { selected = i }
            }
        case .pointAction(let i, let at): if moved(at) && actions.indices.contains(i) { action = i }
        case .actions: if menu { menu = false } else { openMenu() }
        case .actionsFor(let i):
            guard found.indices.contains(i) && naming.isEmpty else { return }
            selected = i
            menu = false
            openMenu()
        case .stepAction(let by): action = (action + by + actions.count) % actions.count
        case .runAction: act(actions[action])
        case .act(let a): act(a)
        case .saveAlias: saveAlias()
        case .leaveAlias: stopNaming()
        // Clicking anywhere else puts the launcher away.
        case .focus(let on): if on { hadFocus = true } else if hadFocus { hide() }

        case .openSettings:
            if !shown { show() }
            login = mac.login
            if page == .settings { return }
            go(.settings)
            choice = .shortcut
        case .back: back()
        case .openUpdate: go(.update)
        case .openAppearance:
            go(.appearance)
            choice = .theme
        case .openSetup:
            go(.setup)
            choice = .folder
        case .askFolder: askFolder()
        case .choseFolder(let path): choseFolder(path)
        case .forgetFolder: forgetFolder()
        case .openPicker(let slot): openPicker(slot)
        case .pickApp(let app): pickApp(app)
        case .askApp: askApp()
        case .choseApp(let app): choseApp(app)
        case .repos(let folder, let all, let others): gotRepos(folder, all, others: others)
        case .openNotes:
            go(.notes)
            // Asked for once. A version without notes may get them later.
            if reading != .loading && story.isEmpty {
                reading = .loading
                mac.getNotes(version)
            }
        case .openYours:
            go(.yours)
            own = ""
            control = .favorite
            ownOffset = 0
            kept = []

        case .checkNow:
            guard work == .idle else { return }
            work = .checking
            asked = true
            upToDate = false
            updateProblem = ""
            mac.checkUpdate()
        case .watchUpdates:
            prefs.updates.toggle()
            save()
            mac.watchUpdates(prefs.updates)
        // The only way anything is ever downloaded.
        case .update:
            guard work == .idle && !newest.isEmpty else { return }
            work = .installing
            updateProblem = ""
            mac.installUpdate()
        case .notNow:
            prefs.skipped = newest
            save()
            updateProblem = ""
            back()
        case .rest(let time): if time == opened { pulsing = false }

        case .theme(let t): prefs.theme = t; save()
        case .coloring(let c): prefs.coloring = c; save()
        case .swatch(let c): prefs.swatch = c; save()
        case .glow(let on): prefs.glow = on; save()
        case .solid(let on): prefs.solid = on; save()
        case .engine(let e): prefs.engine = e; save()
        case .record: record(.cue)
        case .recordRepos: if prefs.folder == nil { askFolder(thenKeys: true) } else { record(.repos) }
        case .login:
            // While it waits for approval it is registered, so pressing it again takes it back.
            let done = mac.setLogin(login == .off)
            login = mac.login
            loginProblem = done || login == .needsApproval ? "" : "macOS didn't allow the change. Move Cue to your Applications folder and try again."
        case .loginSettings: mac.openLoginSettings()
        case .quit, .updateInstalled: mac.quitCue()

        case .themeChanged: systemDark = mac.systemDark
        case .reopen: if !shown { show() }
        case .recorded(let h): recorded(h)
        case .recordCancelled: recorder = nil; hotkeyProblem = ""
        case .openFailed:
            let why = launchProblem
            show()
            launchProblem = why
        case .updateChecked(let version, let notes): checked(version, notes)
        case .updateFailed(let why): updateFailed(why)
        case .notes(let text):
            story = Release.read(text ?? "")
            reading = text == nil ? .failed : .done
        }
    }

    // MARK: Showing and hiding

    /// Puts Cue away. It comes back to the search, whatever was showing.
    func hide() {
        toSearch()
        inside = false
        shown = false
        hadFocus = false
        holding = false
    }

    private func openMenu() {
        guard let app = target else { return }
        running = repo(selected) == nil && mac.running(app.path)
        action = 0
        menu = true
    }

    func show() {
        reduced = mac.opaque
        still = mac.still
        findApps()
        findRepos()
        inside = false
        query = ""
        note = ""
        launchProblem = ""
        refilter()
        place = mac.place(CGSize(width: Self.width, height: Self.height))
        shown = true
        hadFocus = false
        pointer = nil
        opened += 1
        pulsing = true
        mac.after(Self.pulses, .rest(opened))
    }

    /// To another page, from where Esc comes back to this one.
    func go(_ to: Page) { go(to, by: trail + [page]) }
    func go(_ to: Page, by way: [Page]) {
        if page == to { return }
        tidy()
        trail = way
        page = to
    }

    /// To the page this one was opened from.
    private func back() {
        if page == .search { if inside { leave() }; return }
        let changed = page == .yours, looks = page == .appearance, setup = page == .setup, picked = page == .pick
        tidy()
        page = trail.popLast() ?? .search
        // The list may not be what it was.
        if changed { refresh() }
        if looks && page == .settings { choice = .appearance }
        if setup && page == .settings { choice = .repos }
        if picked && page == .setup { choice = picking.line }
    }

    /// Straight to the search, from whichever page.
    func toSearch() {
        tidy()
        page = .search
        trail = []
    }

    /// Ends what was going on in a page.
    private func tidy() {
        recorder = nil
        stopNaming()
        filter = ""
        menu = false
        upToDate = false
        hotkeyProblem = ""
        loginProblem = ""
    }

    /// Where the window goes. macOS measures from the bottom, so this moves up as the window shrinks and its top stays put.
    public func frame(height: CGFloat) -> CGRect? {
        place.map { CGRect(x: $0.x, y: $0.y + Self.height - height, width: Self.width, height: height) }
    }

    /// Whether the pointer really moved. A list that changes under a pointer at rest may also report one, and
    /// so may a window that opens there; neither should take the selection from the keyboard.
    private func moved(_ to: CGPoint) -> Bool {
        defer { pointer = to }
        return pointer != nil && pointer != to
    }

    func save() {
        saveProblem = prefs.save(home: home, dev: dev, files: files) ? "" : "Couldn't save your settings. Check that there is space on this disk."
    }

    // MARK: The shortcuts

    /// What to call the shortcuts on this keyboard.
    func nameHotkeys() {
        keys = prefs.hotkey.pieces(typed: mac.keyText(prefs.hotkey.code))
        reposKeys = prefs.reposHotkey.map { $0.pieces(typed: mac.keyText($0.code)) } ?? []
    }

    /// Starts recording a shortcut, or stops.
    func record(_ which: Opens) {
        hotkeyProblem = ""
        recorder = recorder == which ? nil : which
    }

    private func recorded(_ h: Hotkey) {
        guard let which = recorder else { return }
        // Cue itself always has one.
        if which == .repos && h == .delete {
            recorder = nil
            keepRepos(nil)
            return
        }
        guard h.usable else { hotkeyProblem = "Hold ⌘, ⌥ or ⌃ with a key."; return }
        recorder = nil
        if h == (which == .cue ? prefs.reposHotkey : prefs.hotkey) {
            hotkeyProblem = which == .cue ? "That shortcut already opens Repos. Pick a different one." : "That shortcut already opens Cue. Pick a different one."
            return
        }
        if mac.taken(h) {
            hotkeyProblem = "macOS already uses that shortcut. Pick another, or turn it off in System Settings › Keyboard."
            return
        }
        hotkeyProblem = ""
        if which == .repos {
            // Tried at once, so that one that is refused never takes the place of the old one.
            if mac.bind(h, for: .repos) { reposBound = h; keepRepos(h) } else { hotkeyProblem = Self.used }
            return
        }
        prefs.hotkey = h
        nameHotkeys()
        save()
    }

    private func keepRepos(_ h: Hotkey?) {
        hotkeyProblem = ""
        prefs.reposHotkey = h
        reposRefused = false
        nameHotkeys()
        save()
    }

    /// The same as `bind` for that of Repos, which there only is with a folder. Cue still has its own when macOS refuses
    /// this one, so that is only said where it can be changed.
    private func bindRepos() {
        let want = recording || prefs.folder == nil ? nil : prefs.reposHotkey
        if want == reposBound { return }
        reposBound = want
        let done = mac.bind(want, for: .repos)
        if want != nil { reposRefused = !done }
    }

    static let used = "Another app is using that shortcut. Pick a different one."

    /// Registers the shortcut again when it changed. While a new one is being recorded there is none,
    /// so that pressing the old one records it. False when macOS refused it.
    private func bind() -> Bool {
        let want = recording ? nil : prefs.hotkey
        if want == bound { return true }
        bound = want
        if mac.bind(want, for: .cue) {
            if want != nil { good = want }
            return true
        }
        hotkeyProblem = Self.used
        if let old = good, old != want {
            prefs.hotkey = old
            nameHotkeys()
            save()
            bound = old
            _ = mac.bind(old, for: .cue)
        }
        return false
    }
}
