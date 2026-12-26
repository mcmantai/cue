import AppKit
import CueCore

/// What a release says about itself, laid out as it is on GitHub. Scrolls when it is long, `top` below what is above it.
private func story(_ parts: [Release.Part], _ l: Look, top: CGFloat) -> NSView {
    let all = column(parts.map { part in
        if part.kind == .heading {
            let t = label(18, .semibold)
            t.say(part.text, l.text)
            return t
        }
        let t = Paragraph(14)
        t.say(part.text, l.text)
        if part.kind == .text { return t }
        let dot = label(14)
        dot.say("•", l.soft)
        dot.setContentHuggingPriority(.required, for: .horizontal)
        let r = row([dot, t], gap: 10)
        r.alignment = .firstBaseline
        return r
    }, gap: 10)
    for (i, part) in parts.enumerated().dropFirst() where part.kind == .heading { all.setCustomSpacing(22, after: all.arrangedSubviews[i - 1]) }
    return scrolling(all, .init(top: top, left: 24, bottom: 20, right: 24))
}

/// A part of a page that is made again when what it shows is different.
/// Not a generic class: Swift 6.3 crashes on one when it optimises for macOS 15.
private final class Slot: NSView {
    private var value: Any?

    func draw<Value: Equatable>(_ new: Value, _ make: () -> NSView) {
        if let old = value as? Value, old == new { return }
        value = new
        for v in subviews { v.removeFromSuperview() }
        fill(with: make())
    }
}

private func slot() -> Slot {
    let s = Slot()
    s.setContentHuggingPriority(.init(1), for: .vertical)
    return s
}

/// Offers a new version.
final class UpdatePage: PageView {
    private struct Shown: Equatable { var notes: [Release.Part], dark: Bool, opaque: Bool }
    private let mark = Mark(40), new = label(18, .medium), old = label(12), line = rule()
    private let notes = slot()
    private let how = Paragraph(12), no: Button, yes: Button

    init(_ s: Launcher) {
        no = Button("Not now", height: 30, keys: ["esc"]) { s.send(.notNow) }
        yes = Button("Update", height: 30, keys: ["↩"]) { s.send(.update) }
        super.init(s, back: .back)
        let about = row([mark, column([new, old], gap: 3).filling()], gap: 16, left: 24, right: 24, height: 80)
        about.edgeInsets.top = 16
        about.edgeInsets.bottom = 4
        lay([about, notes, line, row([how, no, yes], gap: 10, left: 24, right: 14, height: 48)])
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ l: Look) {
        let s = launcher, busy = s.work == .installing
        draw(l, "Update")
        mark.draw(l, still: s.calm)
        new.say("Cue \(s.newest) is ready", l.text)
        old.say("You have \(s.version)", l.soft)
        notes.draw(Shown(notes: s.notes, dark: s.dark, opaque: s.opaque)) { story(s.notes, l, top: 10) }
        line.fill = l.line
        if busy { how.say("Downloading and checking. Cue will close and reopen.", l.soft) }
        else if s.updateProblem.isEmpty { how.say("Cue closes and reopens to update.", l.soft) }
        else { how.say(s.updateProblem, l.bad) }
        no.isHidden = busy
        yes.isHidden = busy
        no.draw(l, filled: true)
        // The other way round, to stand out.
        var strong = l
        strong.fill = l.text
        strong.fillHover = l.text
        strong.text = l.onText
        yes.draw(strong, s.updateProblem.isEmpty ? "Update" : "Try again", filled: true)
    }
}

/// What is new in this version.
final class NotesPage: PageView {
    private struct Shown: Equatable { var story: [Release.Part], reading: Reading, dark: Bool, opaque: Bool }
    private let body = slot()

    init(_ s: Launcher) {
        super.init(s, back: .openSettings)
        lay([body])
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ l: Look) {
        let s = launcher
        draw(l, "Cue \(s.version)")
        body.draw(Shown(story: s.story, reading: s.reading, dark: s.dark, opaque: s.opaque)) {
            switch s.reading {
            case .done: return s.story.isEmpty ? aside("There are no release notes for this version yet.", l) : story(s.story, l, top: 20)
            case .failed:
                let again = Button("Try again") { s.send(.openNotes) }
                again.draw(l, filled: true)
                return aside("Couldn't reach GitHub. Check your connection and try again.", l, [again])
            case .not, .loading: return aside("Getting the release notes…", l)
            }
        }
    }
}

/// The apps that are left out of the list, where they can be brought back.
final class HiddenPage: PageView {
    private struct Shown: Equatable { var apps: [App], dark: Bool, opaque: Bool }
    private let body = slot()
    private let line = rule(), unsaved = label(12), foot: NSStackView

    init(_ s: Launcher) {
        foot = row([unsaved.filling()], left: 24, right: 24, height: 36)
        super.init(s, back: .openSettings)
        lay([body, line, foot])
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ l: Look) {
        let s = launcher, all = s.hiddenApps
        draw(l, "Hidden apps")
        body.draw(Shown(apps: all.map { s.apps[$0] }, dark: s.dark, opaque: s.opaque)) {
            if all.isEmpty { return aside("No apps are hidden.", l) }
            return scrolling(column(all.map { i in
                let icon = NSImageView(image: CueApp.icon(of: s.apps[i].path)).fixed(width: 28, height: 28)
                let name = label(16, .medium), unhide = Button("Unhide") { s.send(.unhide(i)) }
                icon.imageScaling = .scaleProportionallyUpOrDown
                name.say(s.apps[i].name, l.text)
                unhide.draw(l, filled: true)
                unhide.setAccessibilityLabel("Unhide \(s.apps[i].name)")
                return row([icon, name.filling(), unhide], gap: 10, left: 20, right: 24, height: Launcher.row)
            }), .init(top: 8, left: 0, bottom: 8, right: 0))
        }
        let saved = s.saveProblem.isEmpty
        line.isHidden = saved
        foot.isHidden = saved
        line.fill = l.line
        unsaved.say(s.saveProblem, l.bad)
    }
}
