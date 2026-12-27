import AppKit
import CueCore

/// What a release says about itself, laid out as it is on GitHub. Scrolls when it is long, `top` below what is above it.
private func story(_ parts: [Release.Part], _ l: Look, top: CGFloat) -> NSView {
    let all = column(parts.map { part in
        if part.kind == .heading {
            let t = label(16, .semibold)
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
    }, gap: 8)
    for (i, part) in parts.enumerated().dropFirst() where part.kind == .heading { all.setCustomSpacing(18, after: all.arrangedSubviews[i - 1]) }
    return scrolling(all, .init(top: top, left: 28, bottom: 24, right: 28))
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
    private let mark = Mark(56), new = label(26, .semibold), old = label(14)
    private let notes = slot()
    private let how = Paragraph(12), no: Button, yes: Button

    init(_ s: Launcher) {
        no = Button("Not now", height: 34, pad: 16, radius: 10) { s.send(.notNow) }
        yes = Button("Update", height: 34, pad: 16, radius: 10, weight: .semibold) { s.send(.update) }
        super.init(s, back: .back)
        let about = row([mark, column([new, old], gap: 3).filling()], gap: 18, left: 28, right: 28, height: 90)
        about.edgeInsets.top = 20
        lay([about, notes, row([how, no, yes], gap: 10, left: 28, right: 18, height: 58)], headed: false)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ l: Look) {
        let s = launcher, busy = s.work == .installing
        mark.draw(l, still: s.calm)
        new.say(busy ? "Updating to \(s.newest)…" : "Cue \(s.newest) is ready", l.text)
        old.say("You have \(s.version)", l.soft)
        notes.draw(Shown(notes: s.notes, dark: s.dark, opaque: s.opaque)) { story(s.notes, l, top: 10) }
        if busy { how.say("Downloading and checking. Cue will close and reopen.", l.soft) }
        else if s.updateProblem.isEmpty { how.say("Cue closes and reopens to update.", l.soft) }
        else { how.say(s.updateProblem, l.bad) }
        no.isHidden = busy
        yes.isHidden = busy
        no.draw(l, filled: true)
        // The other way round, to stand out.
        var strong = l
        strong.fill = l.key
        strong.fillHover = l.key
        strong.text = l.onKey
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
        draw(l, "What’s new in \(s.version)")
        body.draw(Shown(story: s.story, reading: s.reading, dark: s.dark, opaque: s.opaque)) {
            switch s.reading {
            case .done: return s.story.isEmpty ? aside("There are no release notes for this version yet.", l) : story(s.story, l, top: 6)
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
    private let unsaved = label(12), foot: NSStackView

    init(_ s: Launcher) {
        foot = row([unsaved.filling()], left: 24, right: 24, height: 36)
        super.init(s, back: .openSettings)
        lay([body, foot])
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
            }), .init(top: 0, left: 0, bottom: 14, right: 0))
        }
        let saved = s.saveProblem.isEmpty
        foot.isHidden = saved
        unsaved.say(s.saveProblem, l.bad)
    }
}
