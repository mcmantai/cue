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
            Line(row: $1, title: launcher.title($1), path: launcher.app($0)?.path, part: launcher.headed($0) ? launcher.part($0) : nil)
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
    func tableView(_ tableView: NSTableView, heightOfRow i: Int) -> CGFloat { Launcher.row + (shown[i].part == nil ? 0 : Launcher.head) }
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
            return i >= 0 && at.y >= rect(ofRow: i).maxY - Launcher.row ? i : nil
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
    }
}

/// An app in the list, or something else, with the line that starts its part of the list above it.
final class ResultCell: NSView {
    private let launcher: Launcher
    private let part = label(12), name = label(16), aside = label(12)
    private let back = Box(radius: 12), icon = NSImageView(), alias = Caps(), number = Caps()
    private let enter = Box(radius: 8), enterKey = label(13, .semibold)
    private var index = 0
    /// The app's path, or the symbol of what isn't one.
    private var picture: String?
    private var on = false

    init(_ launcher: Launcher) {
        self.launcher = launcher
        super.init(frame: .zero)
        enterKey.stringValue = "↩"
        icon.imageScaling = .scaleProportionallyUpOrDown
        enter.addSubview(enterKey)
        for v in [part, back, icon, name, aside, alias, number, enter] { addSubview(v) }
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }

    /// The selected app's icon springs up a little, in room that is always there.
    private var iconFrame: CGRect {
        let size: CGFloat = on ? 33 : 28
        return CGRect(x: 9 + (34 - size) / 2, y: bounds.height - Launcher.row + (Launcher.row - size) / 2, width: size, height: size)
    }

    func draw(_ i: Int, _ s: Launcher, _ l: Look, moving: Bool) {
        let row = s.found[i], app = s.app(i), title = s.title(row), naming = !s.naming.isEmpty
        let was = on
        index = i
        on = i == s.selected
        part.isHidden = !s.headed(i)
        if s.headed(i) { part.say(s.part(i), l.soft) }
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
        name.font = .systemFont(ofSize: 16, weight: on ? .semibold : .medium)
        name.say(title, l.text)
        // What to know about the row: that the app is hidden, or what Return does when it opens nothing.
        let word = if case .answer = row { "Copy" } else { hidden && !naming ? "Hidden" : "" }
        aside.isHidden = word.isEmpty
        aside.say(word, l.soft)
        let own = naming ? "" : app.map { s.alias($0.path) } ?? ""
        alias.isHidden = own.isEmpty
        if !own.isEmpty { alias.draw(l, [own]) }
        // While ⌘ is held down, what to press with it takes the place of Return.
        let n = s.number(i)
        number.isHidden = n == nil
        if let n { number.draw(l, ["⌘", "\(n)"]) }
        enter.isHidden = !on || naming || n != nil
        enter.fill = l.key
        enterKey.textColor = l.onKey
        setAccessibilityLabel([title, own, word].filter { !$0.isEmpty }.joined(separator: ", "))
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
        case .answer: "equal.circle"
        case .web: "magnifyingglass"
        }
    }

    override func layout() {
        super.layout()
        let top = bounds.height - Launcher.row, mid = top + Launcher.row / 2
        func put(_ v: NSView, _ x: CGFloat, _ size: CGSize) { v.frame = CGRect(x: x, y: (mid - size.height / 2).rounded(), width: size.width, height: size.height) }
        part.frame = CGRect(x: 10, y: (top - part.fittingSize.height) / 2, width: bounds.width - 20, height: part.fittingSize.height)
        back.frame = CGRect(x: 0, y: top, width: bounds.width, height: Launcher.row)
        if !(icon.layer?.animationKeys()?.isEmpty == false) && icon.frame.minY != iconFrame.minY { icon.frame = iconFrame }
        var right = bounds.width - 11
        if !enter.isHidden {
            put(enter, right - 28, CGSize(width: 28, height: 24))
            let k = enterKey.fittingSize
            enterKey.frame = CGRect(x: (28 - k.width) / 2, y: (24 - k.height) / 2, width: k.width, height: k.height)
            right -= 37
        }
        for v in [number, alias, aside] where !v.isHidden {
            let size = v.fittingSize
            put(v, right - size.width, size)
            right -= size.width + 9
        }
        // A label's text starts a little inside it.
        put(name, 50, CGSize(width: right - 50, height: name.fittingSize.height))
    }

    override func accessibilityPerformPress() -> Bool { launcher.send(.launch(index)); return true }
}
