import AppKit
import CueCore

/// A search field over a list: of the apps, the settings, or your apps. The field is also where an alias is typed.
final class SearchPage: Box, NSTextFieldDelegate {
    private let launcher: Launcher
    let field = NSTextField()
    private let mark = Mark(24), picture = NSImageView()
    let results: Results
    private let settingLines: SettingLines, own: OwnLines
    private let back: Back, part = label(12)
    private let none = label(14), said = label(13)
    /// What is right of the field: other places to go, or what to do with the alias.
    private let tools = NSStackView(), dev = label(12), hint: Button, settings: Press, gear = NSImageView()
    private let save: Button, cancel: Button
    let more: ActionsMenu

    init(_ s: Launcher) {
        launcher = s
        results = Results(s)
        settingLines = SettingLines(s)
        own = OwnLines(s)
        back = Back(s)
        more = ActionsMenu(s)
        hint = Button("Update", radius: 14, weight: .semibold) { s.send(.openUpdate) }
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
        own.field.delegate = self
        gear.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 15, weight: .medium))
        settings.fill(with: gear)
        dev.stringValue = "Cue Dev"
        tools.spacing = 6
        tools.alignment = .centerY
        tools.distribution = .fill
        for v in [dev, hint, settings.fixed(width: 36, height: 32), cancel, save] { tools.addArrangedSubview(v) }
        // What covers the launcher while the menu is open lies over everything else.
        for v in [mark, back, picture, field, tools, part, results, settingLines, own, none, said, more] { addSubview(v) }
        for v in [mark, back, tools] { v.translatesAutoresizingMaskIntoConstraints = true }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        let w = bounds.width, top = Launcher.top, talks = !said.isHidden
        let h = bounds.height - (talks ? Launcher.said : 0)
        mark.frame = CGRect(x: 22, y: 22, width: 24, height: 24)
        back.frame = CGRect(x: 14, y: 16, width: 36, height: 36)
        picture.frame = CGRect(x: 20, y: 20, width: 28, height: 28)
        let beside = tools.fittingSize.width
        tools.frame = CGRect(x: w - 14 - beside, y: 16, width: beside, height: 36)
        let size = field.fittingSize.height
        field.frame = CGRect(x: 58, y: (34 - size / 2).rounded(), width: w - 58 - beside - 26, height: size)
        let start = launcher.page == .search ? launcher.listTop : top
        part.frame = CGRect(x: 18, y: top + (Launcher.head - part.fittingSize.height) / 2, width: w - 36, height: part.fittingSize.height)
        for v in [results, settingLines, own] { v.frame = CGRect(x: 8, y: start, width: w - 16, height: h - start) }
        let empty = none.fittingSize
        none.frame = CGRect(x: (w - empty.width) / 2, y: top + (h - top - Launcher.foot - empty.height) / 2, width: empty.width, height: empty.height)
        said.frame = CGRect(x: 22, y: h + 2, width: w - 44, height: said.fittingSize.height)
        more.frame = bounds
    }

    /// The list on this page, or nil when nothing is in it.
    private var list: NSScrollView? { [results, settingLines, own].first { !$0.isHidden } }
    /// Where that is.
    var area: CGRect? { list?.frame }

    /// The middle of the selected row, from the top of the window, and how high the row is. The colour comes from there.
    var spot: (y: CGFloat, high: CGFloat) {
        let s = launcher, high: CGFloat, end: CGFloat
        switch s.page {
        case .settings, .appearance, .setup, .pick:
            high = Launcher.settingRow
            end = s.settings.prefix(s.chosen + 1).reduce(0) { $0 + Launcher.settingRow + (s.part($1).isEmpty ? 0 : Launcher.head) }
        case .yours:
            high = Launcher.row
            end = s.ownAbove(s.owned + 1)
        default:
            high = s.found.indices.contains(s.selected) ? s.rowHeight(s.selected) - (s.lined(s.selected) ? Launcher.head : 0) : Launcher.row
            end = s.above(s.selected + 1)
        }
        // How far it really is scrolled, which is more than the launcher knows while it bounces.
        return ((area?.minY ?? Launcher.top) + end - high / 2 - (list?.contentView.bounds.minY ?? 0), high)
    }

    /// What is in the list, and which of it is selected.
    struct Shown: Equatable { var page: Page, rows: [Row] = [], settings: [Setting] = [], own: [Int] = [], naming = "", inside = false }
    var shown: (list: Shown, at: Int) {
        let s = launcher
        return switch s.page {
        case .settings, .appearance, .setup, .pick: (Shown(page: s.page, settings: s.settings), s.chosen)
        case .yours: (Shown(page: s.page, own: s.yours.map(\.app)), s.owned)
        default: (Shown(page: s.page, rows: s.found, naming: s.naming, inside: s.inside), s.selected)
        }
    }

    /// What moves on the page itself.
    func move(_ g: Glide, _ l: Look) {
        mark.tint(l.mark)
        guard let area else { return }
        if !results.isHidden { results.grow(g, from: area.minY) }
        if !own.isHidden { own.grow(g, from: area.minY) }
    }

    /// Where typing goes now, unless nothing is typed.
    var typing: NSTextField? { launcher.menu ? nil : launcher.page == .yours && !launcher.naming.isEmpty ? own.field : field }

    func draw(_ l: Look) {
        let s = launcher, home = s.page == .search, inside = home && s.inside, setting = [.settings, .appearance, .setup, .pick].contains(s.page), naming = home && !s.naming.isEmpty, hinting = home && !inside && s.hinting && !naming && s.query.isEmpty
        mark.isHidden = naming || !home || inside
        back.isHidden = naming || (home && !inside)
        back.draw(l)
        // The Q of an update pulses.
        mark.draw(l, still: s.calm || !hinting)
        picture.isHidden = !naming
        if naming { picture.image = s.repo(s.selected).map { folderIcon($0.color) } ?? CueApp.icon(of: s.naming) }
        if !home { drawField(l, s.filter, hint: s.page == .appearance ? "Appearance" : s.page == .setup ? "Repos" : s.page == .pick ? (s.picking == .editor ? "Choose an editor" : "Choose a terminal") : setting ? "Search settings" : "Find any app") }
        else { drawField(l, naming ? s.draft : s.query, hint: naming ? s.aboutAlias : inside ? "Find a repo" : s.engine == .off ? "Apps or math" : "Apps, math or the web") }

        let empty = home ? s.found.isEmpty : setting ? s.settings.isEmpty : s.yours.isEmpty
        results.isHidden = !home || empty
        settingLines.isHidden = !setting || empty
        own.isHidden = s.page != .yours || empty
        part.isHidden = !home || s.partInSight.isEmpty
        part.say(s.partInSight, l.soft)
        none.isHidden = !empty
        let typed = (home ? s.query : s.filter).trimmingCharacters(in: .whitespaces)
        if inside { none.say(aboutNone(typed), s.lost ? l.bad : l.soft) }
        else { none.say(setting ? "No setting matches “\(typed)”" : !home && typed.isEmpty ? "Type an app’s name to make it a favorite, give it an alias or hide it."
            : s.apps.isEmpty ? "No apps found" : typed.isEmpty ? "Every app is hidden" : "No apps match “\(typed)”", l.soft) }
        let saying = s.saying
        said.isHidden = saying.text.isEmpty
        said.say(saying.text, saying.bad ? l.bad : l.soft)

        // Cue Dev says so, to tell it from the released Cue, which has nothing here.
        dev.isHidden = !home || inside || !s.dev || hinting || naming || !s.query.isEmpty
        dev.textColor = l.soft
        hint.isHidden = !hinting
        // In the selected app's colour, to be noticed.
        var bright = l
        bright.fill = l.selected
        bright.fillHover = l.selected
        hint.draw(bright, s.work == .installing ? "Updating…" : "\(s.newest) is ready", filled: true)
        settings.isHidden = naming || !home
        settings.hover = l.hover
        gear.contentTintColor = l.soft
        save.isHidden = !naming
        cancel.isHidden = !naming
        let removes = naming && s.draft.trimmingCharacters(in: .whitespaces).isEmpty && !s.alias(s.naming).isEmpty
        save.draw(l, removes ? "Remove" : "Save", filled: true)
        cancel.draw(l)

        needsLayout = true
        layoutSubtreeIfNeeded()
        if !results.isHidden { results.draw(l); results.fade(s.more) }
        if !settingLines.isHidden { settingLines.draw(l) }
        if !own.isHidden { own.draw(l); own.fade(s.more) }
        more.draw(l)
    }

    /// Why there are no repos in the list.
    private func aboutNone(_ typed: String) -> String {
        let s = launcher
        if s.lost { return "Cue couldn’t read your repos folder. Choose it again in Settings." }
        if !s.looked { return "Looking for your repos…" }
        return s.repos.isEmpty ? "No Git repositories in this folder" : typed.isEmpty ? "Every repo is hidden" : "No repos match “\(typed)”"
    }

    /// Whether the caret is after everything that was typed, where → has nothing left to do in the text.
    var atEnd: Bool {
        guard let editor = field.currentEditor() else { return true }
        return editor.selectedRange == NSRange(location: (field.stringValue as NSString).length, length: 0)
    }

    /// Typing goes on where it was, so the text is only set when it isn't what was typed.
    private func drawField(_ l: Look, _ text: String, hint: String) {
        field.textColor = l.text
        field.setAccessibilityLabel(hint)
        if field.stringValue != text {
            field.stringValue = text
            field.currentEditor()?.selectedRange = NSRange(location: (text as NSString).length, length: 0)
        }
        // While there is text, the field wouldn't pass a new hint on to what is being typed in, and later show the old one.
        let new = NSAttributedString(string: hint, attributes: [.font: NSFont.systemFont(ofSize: 26, weight: .medium), .foregroundColor: l.hint])
        if text.isEmpty && field.placeholderAttributedString != new { field.placeholderAttributedString = new }
        guard let editor = field.currentEditor() as? NSTextView else { return }
        editor.insertionPointColor = l.mark
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isContinuousSpellCheckingEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
    }

    func controlTextDidChange(_ notification: Notification) { if let typing { launcher.send(.typed(typing.stringValue)) } }

    /// Whether letters are being put together, as in Japanese. Then every key is for that.
    var composing: Bool { (typing?.currentEditor() as? NSTextView)?.hasMarkedText() == true }
}
