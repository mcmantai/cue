import AppKit
import CueCore

/// The rows of the list, one below the other.
final class Results: NSScrollView, NSTableViewDataSource, NSTableViewDelegate {
    private let launcher: Launcher
    private let table: Table
    private var look: Look?
    /// What the rows were made for, and how far down the launcher last knew the list to be.
    private var shown: [Line] = []
    private var offset: CGFloat = 0

    private struct Line: Equatable { var row: Row, title: String, path: String?, part: String? }

    init(_ launcher: Launcher) {
        self.launcher = launcher
        table = Table(launcher)
        super.init(frame: .zero)
        drawsBackground = false
        hasVerticalScroller = false
        verticalScrollElasticity = .allowed
        automaticallyAdjustsContentInsets = false
        contentInsets.bottom = Launcher.foot
        let column = NSTableColumn()
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.dataSource = self
        table.delegate = self
        documentView = table
        contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: contentView)
    }
    required init?(coder: NSCoder) { fatalError() }

    /// By the trackpad. Past the ends it bounces, which the launcher needn't know.
    @objc private func scrolled() {
        guard !drawing else { return }
        launcher.send(.scrolled(contentView.bounds.minY))
    }
    private var drawing = false

    func draw(_ l: Look) {
        // The launcher heard of this from here.
        look = l
        drawing = true
        defer { drawing = false }
        let lines = launcher.found.enumerated().map {
            Line(row: $1, title: launcher.title($1), path: launcher.app($0)?.path, part: launcher.lined($0) ? launcher.part($0) : nil)
        }
        let same = lines == shown
        if !same {
            shown = lines
            table.reloadData()
            table.tile()
        }
        table.enumerateAvailableRowViews { view, i in (view.view(atColumn: 0) as? ResultCell)?.draw(i, launcher, l, moving: same) }
        if !same || launcher.offset != offset {
            contentView.scroll(to: CGPoint(x: 0, y: launcher.offset))
            reflectScrolledClipView(contentView)
        }
        offset = launcher.offset
    }

    func numberOfRows(in tableView: NSTableView) -> Int { shown.count }
    func tableView(_ tableView: NSTableView, heightOfRow i: Int) -> CGFloat { launcher.found.indices.contains(i) ? launcher.rowHeight(i) : Launcher.row }
    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool { false }
    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row i: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("app")
        let cell = tableView.makeView(withIdentifier: id, owner: nil) as? ResultCell ?? ResultCell(launcher)
        cell.identifier = id
        if let look, launcher.found.indices.contains(i) { cell.draw(i, launcher, look, moving: false) }
        return cell
    }

    /// Tells the launcher where the pointer is and what was clicked. The launcher does the selecting.
    private final class Table: NSTableView {
        private let launcher: Launcher

        init(_ launcher: Launcher) {
            self.launcher = launcher
            super.init(frame: .zero)
            headerView = nil
            style = .plain
            backgroundColor = .clear
            intercellSpacing = .zero
            selectionHighlightStyle = .none
            refusesFirstResponder = true
            focusRingType = .none
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
        }
        required init?(coder: NSCoder) { fatalError() }

        /// The app under the pointer, but not the line above it.
        private func app(at event: NSEvent) -> Int? {
            let at = convert(event.locationInWindow, from: nil), i = row(at: at)
            return i >= 0 && at.y >= rect(ofRow: i).minY + (launcher.lined(i) ? Launcher.head : 0) ? i : nil
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseMoved(with event: NSEvent) {
            guard !launcher.menu, let i = app(at: event) else { return }
            // From the top of the screen, where the window stays as it changes its height.
            launcher.send(.point(i, NSEvent.mouseLocation))
        }
        private var pressed: Int?
        override func mouseDown(with event: NSEvent) { pressed = app(at: event) }
        override func mouseUp(with event: NSEvent) { if let i = pressed, app(at: event) == i { launcher.send(.launch(i)) } }
        override func rightMouseDown(with event: NSEvent) { if let i = app(at: event) { launcher.send(.actionsFor(i)) } }
    }
}

/// An app in the list, or something else, with the line that starts its part of the list above it.
final class ResultCell: NSView {
    private let launcher: Launcher
    private let part = label(12), name = label(16), aside = label(12)
    private let back = Box(radius: 12), icon = NSImageView(), mark = Mark(22), alias = Caps(), dot = Box(radius: 2.5)
    private var index = 0
    /// The app's path, or the symbol of what isn't one.
    private var picture: String?
    private var on = false
    /// Whether it is what a sum comes to, which is written large and needs no picture.
    private var answer = false

    init(_ launcher: Launcher) {
        self.launcher = launcher
        super.init(frame: .zero)
        icon.imageScaling = .scaleProportionallyUpOrDown
        for v in [part, back, icon, mark, name, dot, aside, alias] { addSubview(v) }
        mark.translatesAutoresizingMaskIntoConstraints = true
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }

    /// Where the row itself starts, below the line above it.
    private var top: CGFloat { part.isHidden ? 0 : Launcher.head }

    /// The selected app's icon springs up a little, in room that is always there.
    private var iconFrame: CGRect {
        let size: CGFloat = on ? 33 : 28
        return CGRect(x: 9 + (34 - size) / 2, y: top + (bounds.height - top - size) / 2, width: size, height: size)
    }

    func draw(_ i: Int, _ s: Launcher, _ l: Look, moving: Bool) {
        let row = s.found[i], app = s.app(i), title = s.title(row), naming = !s.naming.isEmpty
        let was = on
        index = i
        on = i == s.selected
        part.isHidden = !s.lined(i)
        if s.lined(i) { part.say(s.part(i), l.soft) }
        back.fill = on ? l.selected : nil
        let shows = app?.path ?? Self.symbol(row), hidden = app.map { s.hidden($0.path) } ?? false
        if picture != shows {
            picture = shows
            icon.image = app == nil ? NSImage(systemSymbolName: shows, accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 20, weight: .regular))
                : CueApp.icon(of: shows)
            icon.imageScaling = app == nil ? .scaleNone : .scaleProportionallyUpOrDown
        }
        icon.contentTintColor = app == nil ? l.text : nil
        icon.alphaValue = hidden ? 0.55 : 1
        if case .answer = row { answer = true } else { answer = false }
        var ours = false
        if case .cue = row { ours = true }
        icon.isHidden = answer || ours
        mark.isHidden = !ours
        mark.draw(l)
        name.font = .systemFont(ofSize: answer ? 44 : 16, weight: on || answer ? .semibold : .medium)
        name.say(title, l.text)
        dot.isHidden = !s.isOpen(i) || naming
        dot.fill = l.text
        // What to know about the row: the key that opens it while ⌘ is held down, or that the app is hidden and what Return does.
        let n = s.number(i)
        let word = naming ? "" : n.map { "⌘\($0)" } ?? [hidden ? "Hidden" : "", on ? "\(s.verb(i)) ↩" : ""].filter { !$0.isEmpty }.joined(separator: "  ·  ")
        aside.isHidden = word.isEmpty
        aside.say(word, l.soft)
        let own = naming ? "" : app.map { s.alias($0.path) } ?? ""
        alias.isHidden = own.isEmpty
        if !own.isEmpty { alias.draw(l, [own]) }
        setAccessibilityLabel([title, s.isOpen(i) ? "open" : "", own, hidden ? "Hidden" : ""].filter { !$0.isEmpty }.joined(separator: ", "))
        setAccessibilitySelected(on)

        if moving && was != on && !s.still {
            NSAnimationContext.runAnimationGroup { c in
                c.duration = 0.25
                c.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 1.4, 0.6, 1)
                icon.animator().frame = iconFrame
            }
        } else { icon.frame = iconFrame }
        needsLayout = true
    }

    private static func symbol(_ row: Row) -> String {
        switch row {
        case .app: ""
        case .update: "arrow.down.circle"
        case .answer: "equal"
        case .web: "globe"
        // Those have the Q.
        case .cue: "q.circle"
        }
    }

    override func layout() {
        super.layout()
        let top = top, mid = (top + bounds.height) / 2
        func put(_ v: NSView, _ x: CGFloat, _ size: CGSize) { v.frame = CGRect(x: x, y: (mid - size.height / 2).rounded(), width: size.width, height: size.height) }
        part.frame = CGRect(x: 10, y: (top - part.fittingSize.height) / 2, width: bounds.width - 20, height: part.fittingSize.height)
        back.frame = CGRect(x: 0, y: top, width: bounds.width, height: bounds.height - top)
        if !(icon.layer?.animationKeys()?.isEmpty == false) && icon.frame.minY != iconFrame.minY { icon.frame = iconFrame }
        put(mark, 15, CGSize(width: 22, height: 22))
        var right = bounds.width - 14
        for v in [aside, alias] where !v.isHidden {
            let size = v.fittingSize
            put(v, right - size.width, size)
            right -= size.width + 9
        }
        // A label's text starts a little inside it.
        let left: CGFloat = answer ? 12 : 50, size = name.fittingSize, width = min(size.width, right - left - (dot.isHidden ? 0 : 14))
        put(name, left, CGSize(width: width, height: size.height))
        put(dot, left + width + 7, CGSize(width: 5, height: 5))
    }

    override func accessibilityPerformPress() -> Bool { launcher.send(.launch(index)); return true }
}
