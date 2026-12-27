import AppKit
import CueCore

/// A search field over a row of icons, or over the apps that match. The field is also where an alias is typed.
final class SearchPage: Box, NSTextFieldDelegate {
    private let launcher: Launcher
    let field = NSTextField()
    private let mark = Mark(24), picture = NSImageView()
    let icons: IconRow, results: Results
    private let none = label(14), said = label(13)
    /// What is right of the field: other places to go, or what to do with the alias.
    private let tools = NSStackView(), dev = label(12), hint: Button, all: Button, settings: Press, gear = NSImageView()
    private let save: Button, cancel: Button
    let more: ActionsMenu

    init(_ s: Launcher) {
        launcher = s
        icons = IconRow(s)
        results = Results(s)
        more = ActionsMenu(s)
        hint = Button("Update", radius: 14, weight: .semibold) { s.send(.openUpdate) }
        all = Button("All apps", height: 32, pad: 8, radius: 9) { s.send(.showAll(!s.all)) }
        settings = Press("Settings", radius: 9) { s.send(.openSettings) }
        save = Button("Save", height: 30) { s.send(.saveAlias) }
        cancel = Button("Cancel", height: 30) { s.send(.leaveAlias) }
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
        gear.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 15, weight: .medium))
        settings.fill(with: gear)
        dev.stringValue = "Cue Dev"
        tools.spacing = 6
        tools.alignment = .centerY
        tools.distribution = .fill
        for v in [dev, hint, all, settings.fixed(width: 36, height: 32), cancel, save] { tools.addArrangedSubview(v) }
        // What covers the launcher while the menu is open lies over everything else.
        for v in [mark, picture, field, tools, icons, results, none, said, more] { addSubview(v) }
        for v in [mark, tools] { v.translatesAutoresizingMaskIntoConstraints = true }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        let w = bounds.width, top = Launcher.top, talks = !said.isHidden
        let h = bounds.height - (talks ? Launcher.said : 0)
        mark.frame = CGRect(x: 22, y: 22, width: 24, height: 24)
        picture.frame = CGRect(x: 20, y: 20, width: 28, height: 28)
        let beside = tools.fittingSize.width
        tools.frame = CGRect(x: w - 14 - beside, y: 16, width: beside, height: 36)
        let size = field.fittingSize.height
        field.frame = CGRect(x: 58, y: (34 - size / 2).rounded(), width: w - 58 - beside - 26, height: size)
        icons.frame = CGRect(x: 0, y: top, width: w, height: Launcher.strip)
        results.frame = CGRect(x: 8, y: top, width: w - 16, height: h - top - Launcher.foot)
        let empty = none.fittingSize
        none.frame = CGRect(x: (w - empty.width) / 2, y: top + (h - top - Launcher.foot - empty.height) / 2, width: empty.width, height: empty.height)
        said.frame = CGRect(x: 22, y: h + 2, width: w - 44, height: said.fittingSize.height)
        more.frame = bounds
    }

    /// Where the selected app is, from the top left of the window. Its colour comes from there.
    var spot: CGPoint {
        let s = launcher
        if s.inRow { return CGPoint(x: s.found.isEmpty ? 0 : s.tile(s.selected).midX, y: Launcher.top + 44) }
        return CGPoint(x: 110, y: Launcher.top + s.above(s.selected + 1) - s.offset - Launcher.row / 2)
    }

    func draw(_ l: Look) {
        let s = launcher, naming = !s.naming.isEmpty, hinting = s.hinting && !naming && s.query.isEmpty
        mark.isHidden = naming
        // The Q of an update pulses.
        mark.draw(l, still: s.calm || !hinting)
        picture.isHidden = !naming
        if naming { picture.image = CueApp.icon(of: s.naming) }
        drawField(l, naming ? s.draft : s.query, hint: naming ? s.aboutAlias : s.engine == .off ? "Apps or math" : "Apps, math or the web")

        icons.draw(l)
        results.isHidden = s.inRow || s.found.isEmpty
        none.isHidden = !s.found.isEmpty
        let typed = s.query.trimmingCharacters(in: .whitespaces)
        none.say(s.apps.isEmpty ? "No apps found" : typed.isEmpty ? "Every app is hidden" : "No apps match “\(typed)”", l.soft)
        let saying = s.saying
        said.isHidden = saying.text.isEmpty
        said.say(saying.text, saying.bad ? l.bad : l.soft)

        // Cue Dev says so, to tell it from the released Cue, which has nothing here.
        dev.isHidden = !s.dev || hinting || naming || !s.query.isEmpty
        dev.textColor = l.soft
        hint.isHidden = !hinting
        // In the selected app's colour, to be noticed.
        var bright = l
        bright.fill = l.selected
        bright.fillHover = l.selected
        hint.draw(bright, s.work == .installing ? "Updating…" : "\(s.newest) is ready", filled: true)
        all.isHidden = naming || !(s.inRow || s.all)
        all.draw(l, s.all ? "Back" : "All apps")
        settings.isHidden = naming
        settings.hover = l.hover
        gear.contentTintColor = l.soft
        save.isHidden = !naming
        cancel.isHidden = !naming
        let removes = naming && s.draft.trimmingCharacters(in: .whitespaces).isEmpty && !s.alias(s.naming).isEmpty
        save.draw(l, removes ? "Remove" : "Save", filled: true)
        cancel.draw(l)

        needsLayout = true
        layoutSubtreeIfNeeded()
        if !results.isHidden { results.draw(l) }
        more.draw(l)
    }

    /// Typing goes on where it was, so the text is only set when it isn't what was typed.
    private func drawField(_ l: Look, _ text: String, hint: String) {
        field.textColor = l.text
        field.placeholderAttributedString = NSAttributedString(string: hint, attributes: [.font: NSFont.systemFont(ofSize: 26, weight: .medium), .foregroundColor: l.hint])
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
