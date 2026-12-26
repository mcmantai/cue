import AppKit
import CueCore

/// A setting: its name, what it does or what went wrong, and its control on the right.
private final class Setting: NSStackView {
    private let name: NSTextField = label(14, .medium), note = Paragraph(12)
    private let line = rule()

    convenience init(_ title: String, first: Bool = false, _ controls: [NSView]) {
        self.init(frame: .zero)
        name.stringValue = title
        let about = column([name.filling(), note], gap: 3).filling()
        let all = NSView()
        all.fill(with: row([about] + controls, gap: 20), .init(top: 14, left: 0, bottom: 14, right: 0))
        orientation = .vertical
        alignment = .leading
        spacing = 0
        for v in first ? [all] : [line, all] {
            addArrangedSubview(v)
            v.widthAnchor.constraint(equalTo: widthAnchor).isActive = true
        }
    }

    func draw(_ l: Look, _ said: String, problem: String = "") {
        name.textColor = l.text
        line.fill = l.line
        if problem.isEmpty { note.say(said, l.soft) } else { note.say(problem, l.bad) }
    }
}

/// The settings, shown in the launcher in place of the search.
final class SettingsPage: PageView {
    private let record: Press, wait = label(13, .medium), keys = Caps()
    private let themes = Box(radius: 8)
    private var choices: [Button] = []
    private let allow: Button, login: Toggle
    private let new: Button, check: Button, updates: Toggle, unavailable = label(13)
    private let show: Button
    private var settings: [Setting] = []
    private let line = rule(), version: Button, unsaved = label(12), quit: Button, foot: NSStackView, gap = spacer()

    init(_ s: Launcher) {
        record = Press("Shortcut", radius: 8) { s.send(.record) }
        allow = Button("Open Login Items") { s.send(.loginSettings) }
        login = Toggle("Open at login") { s.send(.login) }
        new = Button { s.send(.openUpdate) }
        check = Button("Check now") { s.send(.checkNow) }
        updates = Toggle("Check for updates") { s.send(.watchUpdates) }
        show = Button("Show") { s.send(.openHidden) }
        version = Button(pad: 8, radius: 6, size: 12, weight: .regular) { s.send(.openNotes) }
        quit = Button(pad: 8, radius: 6, size: 12) { s.send(.quit) }
        foot = row([version, unsaved.filling(), gap, quit], gap: 12, left: 16, right: 12, height: 36)
        super.init(s, back: .back)

        for v in [wait, keys] {
            v.translatesAutoresizingMaskIntoConstraints = false
            record.addSubview(v)
            NSLayoutConstraint.activate([v.centerXAnchor.constraint(equalTo: record.centerXAnchor), v.centerYAnchor.constraint(equalTo: record.centerYAnchor)])
        }
        wait.stringValue = "Press keys…"
        choices = Theme.allCases.map { t in Button(t.rawValue, height: 26, pad: 0, radius: 6) { s.send(.theme(t)) }.fixed(width: 66) }
        for c in choices { c.center() }
        themes.fill(with: row(choices).hugging(), .init(top: 3, left: 3, bottom: 3, right: 3))
        unavailable.stringValue = "Not available"
        settings = [
            Setting("Shortcut", first: true, [record.fixed(width: 168, height: 34)]),
            Setting("Theme", [themes]),
            Setting("Open at login", [allow, login]),
            Setting("Check for updates", [new, check, updates, unavailable]),
            Setting("Hidden apps", [show]),
        ]
        let body = NSView()
        let list = column(settings)
        list.translatesAutoresizingMaskIntoConstraints = false
        body.addSubview(list)
        NSLayoutConstraint.activate([
            list.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 24),
            list.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -24),
            list.topAnchor.constraint(equalTo: body.topAnchor, constant: 10),
        ])
        body.setContentHuggingPriority(.init(1), for: .vertical)
        lay([body, line, foot])
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ l: Look) {
        let s = launcher, name = s.dev ? "Cue Dev" : "Cue"
        draw(l, "Settings")

        settings[0].draw(l, s.recording ? "Press the new shortcut, or Esc to keep the old one." : "Opens and closes Cue from any app.", problem: s.hotkeyProblem)
        record.hover = l.hover
        record.edge = s.recording ? l.text : l.line
        record.setAccessibilityValue(s.recording ? "Press keys…" : s.keys.joined(separator: " "))
        wait.isHidden = !s.recording
        wait.textColor = l.text
        keys.isHidden = s.recording
        keys.draw(l, s.keys)

        settings[1].draw(l, "System matches your Mac.")
        themes.fill = l.fill
        for (c, t) in zip(choices, Theme.allCases) {
            let on = t == s.prefs.theme
            c.draw(l, color: on ? l.text : l.soft)
            c.rest = on ? l.raised : nil
            c.hover = on ? l.raised : l.hover
            c.setAccessibilitySelected(on)
        }

        settings[2].draw(l, s.login == .unavailable ? "Only available when Cue runs as an app." : "Starts in the background when you log in.",
                         problem: s.login == .needsApproval ? "Allow Cue under Login Items in System Settings to finish turning this on." : s.login == .unavailable ? "" : s.loginProblem)
        allow.isHidden = s.login != .needsApproval
        allow.draw(l, filled: true)
        login.draw(l, on: s.login == .on || s.login == .needsApproval)
        login.enabled = s.login != .unavailable

        settings[3].draw(l, !s.updatable ? "This copy was built on this Mac, so it can't update itself."
            : s.work == .checking ? "Checking…" : s.upToDate ? "Cue is up to date." : "Looks on GitHub once a day, and asks before updating.", problem: s.updateProblem)
        new.isHidden = s.newest.isEmpty
        new.draw(l, "Update to \(s.newest)", filled: true)
        check.isHidden = !s.newest.isEmpty || !s.updatable || s.work == .checking
        check.draw(l, filled: true)
        updates.isHidden = !s.updatable
        updates.draw(l, on: s.prefs.updates)
        unavailable.isHidden = s.updatable
        unavailable.textColor = l.soft

        // Only there when there is something to bring back.
        let n = s.hiddenApps.count
        settings[4].isHidden = n == 0
        settings[4].draw(l, n == 1 ? "1 app is left out of the list." : "\(n) apps are left out of the list.")
        show.draw(l, filled: true)

        line.fill = l.line
        let saved = s.saveProblem.isEmpty
        foot.edgeInsets.left = saved ? 16 : 24
        version.isHidden = !saved
        gap.isHidden = !saved
        unsaved.isHidden = saved
        unsaved.say(s.saveProblem, l.bad)
        version.draw(l, "\(name) \(s.version)")
        quit.draw(l, "Quit \(name)")
    }
}
