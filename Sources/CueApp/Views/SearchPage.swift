import AppKit
import CueCore

/// A search field over the apps that match. The field is also where an alias is typed.
final class SearchPage: Box, NSTextFieldDelegate {
    private let launcher: Launcher
    let field = NSTextField()
    private let mark = Mark(24), icon = NSImageView(), lines = [Box(radius: 0), Box(radius: 0)]
    let results: Results
    private let none = label(14)
    private let foot = NSStackView(), hint: Press, hintMark = Mark(14), hintText = label(12), said = label(12)
    private let save: Button, cancel: Button, actions: Button, settings: Button
    private let more: ActionsMenu

    init(_ s: Launcher) {
        launcher = s
        results = Results(s)
        more = ActionsMenu(s)
        hint = Press("Update", radius: 6) { s.send(.openUpdate) }
        func small(_ name: String, _ keys: [String], _ message: Message) -> Button {
            Button(name, pad: 6, radius: 6, size: 12, weight: .regular, keys: keys) { s.send(message) }
        }
        save = small("Save", ["↩"], .saveAlias)
        cancel = small("Cancel", ["esc"], .leaveAlias)
        actions = small("Actions", ["⌘", "K"], .actions)
        settings = small("Settings", ["⌘", ","], .openSettings)
        super.init(frame: .zero)

        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 26, weight: .semibold)
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        if #available(macOS 15.2, *) { field.allowsWritingTools = false }
        field.isAutomaticTextCompletionEnabled = false
        field.delegate = self
        hint.fill(with: row([hintMark, hintText], gap: 7, left: 6, right: 6).hugging())
        _ = hint.fixed(height: 28)
        foot.spacing = 8
        foot.alignment = .centerY
        foot.distribution = .fill
        for v in [hint, said.filling(), save, cancel, actions, settings] { foot.addArrangedSubview(v) }
        // The menu lies over everything else.
        for v in [mark, icon, field, results, none, foot] + lines + [more] { addSubview(v) }
        for v in [mark, foot] { v.translatesAutoresizingMaskIntoConstraints = true }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        let w = bounds.width, h = bounds.height, top = Launcher.top
        mark.frame = CGRect(x: 22, y: 24, width: 24, height: 24)
        icon.frame = CGRect(x: 20, y: 22, width: 28, height: 28)
        let size = field.fittingSize.height
        field.frame = CGRect(x: 58, y: (36 - size / 2).rounded(), width: w - 78, height: size)
        lines[0].frame = CGRect(x: 0, y: top, width: w, height: 1)
        lines[1].frame = CGRect(x: 0, y: h - 37, width: w, height: 1)
        results.frame = CGRect(x: 8, y: top + 9, width: w - 16, height: h - top - 54)
        let said = none.fittingSize
        none.frame = CGRect(x: (w - said.width) / 2, y: (top + 1 + h - 37 - said.height) / 2, width: said.width, height: said.height)
        foot.frame = CGRect(x: 0, y: h - 36, width: w, height: 36)
        more.frame = bounds
    }

    func draw(_ l: Look) {
        let s = launcher, naming = !s.naming.isEmpty
        mark.isHidden = naming
        mark.draw(l)
        icon.isHidden = !naming
        if naming { icon.image = CueApp.icon(of: s.naming) }
        drawField(l, naming ? s.draft : s.query, hint: naming ? s.aboutAlias : "Search apps")
        for line in lines { line.fill = l.line }

        results.isHidden = s.found.isEmpty
        none.isHidden = !s.found.isEmpty
        let typed = s.query.trimmingCharacters(in: .whitespaces)
        none.say(s.apps.isEmpty ? "No apps found" : typed.isEmpty ? "Every app is hidden" : "No apps match “\(typed)”", l.soft)
        needsLayout = true
        layoutSubtreeIfNeeded()
        results.draw(l)

        // Cue Dev says so, to tell it from the released Cue, which has nothing here.
        let hinting = s.hinting && !naming && s.note.isEmpty
        foot.edgeInsets = .init(top: 0, left: hinting ? 14 : 24, bottom: 0, right: 12)
        hint.isHidden = !hinting
        hint.hover = l.hover
        hintMark.draw(l, still: s.calm || !hinting)
        hintText.say(s.work == .installing ? "Updating…" : "\(s.newest) is ready", l.soft)
        hint.setAccessibilityLabel(hintText.stringValue)
        if s.launchProblem.isEmpty { said.say(naming ? s.aboutAlias : !s.note.isEmpty ? s.note : s.dev && !hinting ? "Cue Dev" : "", l.soft) }
        else { said.say(s.launchProblem, l.bad) }
        save.isHidden = !naming
        cancel.isHidden = !naming
        actions.isHidden = naming || s.target == nil
        settings.isHidden = naming
        let removes = naming && s.draft.trimmingCharacters(in: .whitespaces).isEmpty && !s.alias(s.naming).isEmpty
        save.draw(l, removes ? "Remove" : "Save")
        for b in [cancel, actions, settings] { b.draw(l) }
        more.draw(l)
    }

    /// Typing goes on where it was, so the text is only set when it isn't what was typed.
    private func drawField(_ l: Look, _ text: String, hint: String) {
        field.textColor = l.text
        field.placeholderAttributedString = NSAttributedString(string: hint, attributes: [.font: field.font!, .foregroundColor: l.soft])
        field.setAccessibilityLabel(hint)
        if field.stringValue != text {
            field.stringValue = text
            field.currentEditor()?.selectedRange = NSRange(location: (text as NSString).length, length: 0)
        }
        guard let editor = field.currentEditor() as? NSTextView else { return }
        editor.insertionPointColor = l.mark
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isContinuousSpellCheckingEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
    }

    func controlTextDidChange(_ notification: Notification) { launcher.send(.typed(field.stringValue)) }

    /// Whether letters are being put together, as in Japanese. Then every key is for that.
    var composing: Bool { (field.currentEditor() as? NSTextView)?.hasMarkedText() == true }
}
