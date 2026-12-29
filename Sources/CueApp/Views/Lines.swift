import AppKit
import CueCore

/// A few rows below each other that aren't recycled: the settings, or your apps. The launcher does the selecting.
class Lines: NSScrollView {
    let launcher: Launcher
    private let all = Box(radius: 0)
    fileprivate var lines: [Line] = []
    private var drawing = false

    init(_ launcher: Launcher) {
        self.launcher = launcher
        super.init(frame: .zero)
        drawsBackground = false
        hasVerticalScroller = false
        automaticallyAdjustsContentInsets = false
        documentView = all
        contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: contentView)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { fatalError() }

    @objc private func scrolled() { if !drawing { launcher.send(.scrolled(contentView.bounds.minY)) } }

    override func mouseMoved(with event: NSEvent) {
        let at = all.convert(event.locationInWindow, from: nil)
        guard let i = lines.firstIndex(where: { !$0.isHidden && $0.frame.contains(at) && at.y >= $0.frame.minY + $0.top }) else { return }
        launcher.send(.point(i, NSEvent.mouseLocation))
    }

    /// Has each icon be as large as it is where the highlight is. `y` is how far down the window the list starts.
    func grow(_ g: Glide, from y: CGFloat) {
        for line in lines where !line.isHidden { line.grown = g.grown(Double(y + line.frame.maxY - Launcher.row / 2 - contentView.bounds.minY)) }
    }

    /// Puts rows this high below each other, and has each drawn.
    fileprivate func lay(_ heights: [CGFloat], offset: CGFloat = 0, _ make: () -> Line, _ draw: (Line, Int) -> Void) {
        drawing = true
        defer { drawing = false }
        while lines.count < heights.count {
            let line = make()
            lines.append(line)
            all.addSubview(line)
        }
        var y: CGFloat = 0
        for (i, line) in lines.enumerated() {
            line.isHidden = i >= heights.count
            if line.isHidden { continue }
            line.index = i
            line.frame = CGRect(x: 0, y: y, width: bounds.width, height: heights[i])
            y += heights[i]
            draw(line, i)
        }
        all.frame = CGRect(x: 0, y: 0, width: bounds.width, height: max(y + Launcher.foot, bounds.height))
        if contentView.bounds.minY != offset {
            contentView.scroll(to: CGPoint(x: 0, y: offset))
            reflectScrolledClipView(contentView)
        }
    }
}

/// One of those rows, with the line that starts its part of the list above it.
fileprivate class Line: NSView {
    let launcher: Launcher
    var index = 0
    /// How much of the way its icon has grown.
    var grown = 0.0
    private let part = label(12)
    let name = label(16)
    var top: CGFloat { part.isHidden ? 0 : Launcher.head }
    var mid: CGFloat { (top + bounds.height) / 2 }

    init(_ launcher: Launcher) {
        self.launcher = launcher
        super.init(frame: .zero)
        for v in [part, name] { addSubview(v) }
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }

    /// A click is for a button on the row, or else for the row.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        var v: NSView? = hit
        while let at = v, at !== self {
            if at is Press || (at as? NSTextField)?.isEditable == true { return hit }
            v = at.superview
        }
        return self
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        let at = convert(event.locationInWindow, from: nil)
        if bounds.contains(at) && at.y >= top { clicked() }
    }
    func clicked() {}

    func draw(_ l: Look, _ title: String, part text: String, on: Bool) {
        part.isHidden = text.isEmpty
        part.say(text, l.soft)
        name.font = .systemFont(ofSize: 16, weight: on ? .semibold : .medium)
        name.say(title, l.text)
        setAccessibilitySelected(on)
        needsLayout = true
    }

    override func layout() {
        super.layout()
        part.frame = CGRect(x: 10, y: (top - part.fittingSize.height) / 2, width: bounds.width - 20, height: part.fittingSize.height)
    }

    func put(_ v: NSView, _ x: CGFloat, _ size: CGSize) {
        v.frame = CGRect(x: x, y: (mid - size.height / 2).rounded(), width: size.width, height: size.height)
    }

    /// Puts what is in sight of these side by side, the first at the right edge. Returns where the room left of them ends.
    func fromRight(_ views: [NSView], edge: CGFloat, gap: CGFloat) -> CGFloat {
        var right = bounds.width - edge
        for v in views where !v.isHidden {
            let size = v.fittingSize
            put(v, right - size.width, size)
            right -= size.width + gap
        }
        return right
    }
}

// MARK: The settings

/// A few words side by side, of which one is chosen.
/// Not a generic class: Swift 6.3 crashes on one when it optimises for macOS 15.
private final class Choices: Box {
    let names: [String]
    private let all: [Button]

    init(_ names: [String], _ choose: @escaping (Int) -> Void) {
        self.names = names
        all = names.enumerated().map { n, name in Button(name, height: 24, pad: 10, radius: 6) { choose(n) } }
        super.init(frame: .zero)
        radius = 9
        fill(with: row(all).hugging(), .init(top: 3, left: 3, bottom: 3, right: 3))
    }
    required init?(coder: NSCoder) { fatalError() }

    func draw(_ l: Look, _ chosen: Int) {
        fill = l.fill
        for (n, b) in all.enumerated() {
            let on = n == chosen
            b.draw(l, color: l.text)
            b.rest = on ? l.raised : nil
            b.hover = on ? l.raised : l.hover
            b.setAccessibilitySelected(on)
        }
    }
}

/// A colour to choose, with a ring around it once it is chosen.
private final class Dot: Press {
    private let dot = Box(radius: 9), sign = NSImageView()
    private var on = false

    init(_ s: Swatch, _ choose: @escaping () -> Void) {
        super.init(s.rawValue, radius: 13, choose)
        toolTip = s.rawValue
        _ = fixed(width: 26, height: 26)
        fill(with: dot, .init(top: 4, left: 4, bottom: 4, right: 4))
        guard s == .mac else { return }
        sign.image = NSImage(systemSymbolName: "desktopcomputer", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 9, weight: .semibold))
        sign.contentTintColor = .black
        dot.fill(with: sign)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func updateLayer() {
        super.updateLayer()
        layer!.borderWidth = on ? 2 : 0
    }

    func draw(_ l: Look, _ color: NSColor, on: Bool) {
        self.on = on
        dot.fill = color
        edge = on ? l.text : nil
        hover = l.fillHover
        needsDisplay = true
        setAccessibilitySelected(on)
    }
}

/// The colours side by side.
private final class Dots: NSView {
    private let all: [Dot]

    init(_ choose: @escaping (Int) -> Void) {
        all = Swatch.allCases.enumerated().map { n, s in Dot(s) { choose(n) } }
        super.init(frame: .zero)
        fill(with: row(all, gap: 4).hugging())
    }
    required init?(coder: NSCoder) { fatalError() }

    func draw(_ l: Look, _ s: Launcher) {
        for (dot, swatch) in zip(all, Swatch.allCases) { dot.draw(l, shown(swatch, s), on: swatch == s.swatch) }
    }
}

/// A colour as it is where Cue has it.
private func shown(_ swatch: Swatch, _ s: Launcher) -> NSColor { Shade.glowing(s.hex(swatch), dark: s.dark).color }

final class SettingLines: Lines {
    private final class Row: Line {
        private let tile = Box(radius: 8), icon = NSImageView(), note = label(13), value = label(14)
        private let verb: Button
        private var choices: Choices?
        private var dots: Dots?
        /// The colour beside its name.
        private let drop = Box(radius: 7)
        private var setting: Setting?

        override init(_ s: Launcher) {
            verb = Button(pad: 0, radius: 6) {}
            super.init(s)
            verb.act = { [unowned self] in s.send(.press(index)) }
            for v in [tile, icon, note, value, drop, verb] { addSubview(v) }
        }
        required init?(coder: NSCoder) { fatalError() }

        /// Where there are options, those are to be clicked.
        override func clicked() { if choices == nil && dots == nil { launcher.send(.press(index)) } }
        override func accessibilityPerformPress() -> Bool { launcher.send(.press(index)); return true }

        func draw(_ i: Int, _ l: Look) {
            let s = launcher, it = s.settings[i], on = i == s.chosen
            draw(l, s.title(it), part: s.part(it), on: on)
            if setting != it {
                setting = it
                if case .app(let app) = it {
                    icon.image = whereIs(app).map { CueApp.icon(of: $0.path) }
                    icon.imageScaling = .scaleProportionallyUpOrDown
                } else {
                    icon.image = NSImage(systemSymbolName: Self.symbol(it), accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 14, weight: .medium))
                    icon.imageScaling = .scaleProportionallyDown
                }
            }
            // An app's icon has a tile of its own.
            if case .app = it { tile.isHidden = true } else { tile.isHidden = false }
            tile.fill = l.fill
            icon.contentTintColor = l.text
            let options = on && it != .swatch ? s.options(it) : [], said = on ? s.note(it) : "", does = on ? s.verb(it) : ""
            if (choices?.names ?? []) != options {
                choices?.removeFromSuperview()
                choices = options.isEmpty ? nil : Choices(options) { s.send(.choose($0)) }
                if let choices { addSubview(choices) }
            }
            choices?.draw(l, s.option(it))
            if (dots != nil) != (on && it == .swatch) {
                dots?.removeFromSuperview()
                dots = dots == nil ? Dots { s.send(.choose($0)) } : nil
                if let dots { addSubview(dots) }
            }
            dots?.draw(l, s)
            drop.isHidden = on || it != .swatch
            if !drop.isHidden { drop.fill = shown(s.swatch, s) }
            note.isHidden = said.isEmpty
            note.say(said, l.soft)
            // The options say what it is, and so may the note.
            let now = s.value(it)
            value.isHidden = now.isEmpty || !options.isEmpty || dots != nil || ([.yours, .repos].contains(it) && on)
            value.say(now, l.soft)
            verb.isHidden = does.isEmpty
            verb.draw(l, "\(does) ↩")
            verb.hover = nil
            setAccessibilityLabel([s.title(it), now == "✓" ? "chosen" : now].filter { !$0.isEmpty }.joined(separator: ", "))
        }

        private static func symbol(_ s: Setting) -> String {
            switch s {
            case .shortcut, .reposKeys: "keyboard"
            case .appearance: "paintpalette"
            case .theme: "circle.lefthalf.filled"
            case .coloring: "swatchpalette"
            case .swatch: "drop"
            case .glow: "sun.max"
            case .background: "square.on.square"
            case .login: "rectangle.portrait.and.arrow.right"
            case .web: "globe"
            case .yours: "star"
            case .repos, .folder: "folder"
            case .editor: "chevron.left.forwardslash.chevron.right"
            case .terminal: "terminal"
            case .another: "plus"
            // Those have their icon.
            case .app: "app"
            case .updates: "arrow.down.circle"
            case .notes: "doc.text"
            case .quit, .forget: "power"
            }
        }

        override func layout() {
            super.layout()
            put(tile, 12, CGSize(width: 28, height: 28))
            put(icon, 12, CGSize(width: 28, height: 28))
            let right = fromRight([verb, choices, dots, value].compactMap { $0 }, edge: 14, gap: 12), size = name.fittingSize
            put(name, 50, size)
            put(drop, right - 10, CGSize(width: 14, height: 14))
            let x = 50 + size.width + 8
            put(note, x, CGSize(width: max(0, min(note.fittingSize.width, right - x)), height: note.fittingSize.height))
        }
    }

    func draw(_ l: Look) {
        let s = launcher
        lay(s.settings.map { Launcher.settingRow + (s.part($0).isEmpty ? 0 : Launcher.head) }, { Row(s) }) { ($0 as? Row)?.draw($1, l) }
    }
}

// MARK: Your apps

final class OwnLines: Lines {
    /// Where an alias is typed, on the row of its app.
    let field = NSTextField()

    override init(_ s: Launcher) {
        super.init(s)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 13, weight: .semibold)
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        if #available(macOS 15.2, *) { field.allowsWritingTools = false }
        field.isAutomaticTextCompletionEnabled = false
        field.setAccessibilityLabel("Alias")
    }
    required init?(coder: NSCoder) { fatalError() }

    private final class Row: Line {
        private let icon = NSImageView(), star = NSImageView(), alias = Caps(), aside = label(13)
        private let favorite: Press, big = NSImageView(), rename: Button, hide: Button, box = Box(radius: 8)
        private let field: NSTextField
        private var path = "", on = false

        init(_ s: Launcher, _ field: NSTextField) {
            self.field = field
            favorite = Press("Favorite", radius: 8) {}
            rename = Button(height: 28, radius: 8, weight: .semibold) {}
            hide = Button(height: 28, radius: 8, weight: .semibold) {}
            super.init(s)
            for (b, c) in [(favorite, Control.favorite), (rename, .alias), (hide, .hide)] { b.act = { [unowned self] in s.send(.use(index, c)) } }
            for b in [rename, hide] {
                b.center()
                b.translatesAutoresizingMaskIntoConstraints = true
            }
            // What to press is on its buttons.
            setAccessibilityRole(.group)
            _ = favorite.fixed(width: 34, height: 28)
            favorite.fill(with: big)
            icon.imageScaling = .scaleProportionallyUpOrDown
            star.image = NSImage(systemSymbolName: "star.fill", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 12, weight: .medium))
            for v in [icon, star, alias, aside, favorite, rename, hide, box] { addSubview(v) }
        }
        required init?(coder: NSCoder) { fatalError() }

        func draw(_ i: Int, _ mine: Launcher.Owned, _ l: Look, on: Bool) {
            let s = launcher, app = s.apps[mine.app], own = s.alias(app.path), hidden = s.hidden(app.path), liked = s.favorite(app.path)
            let typing = on && !s.naming.isEmpty, searching = !s.filter.isEmpty
            self.on = on
            draw(l, app.name, part: mine.part, on: on)
            if path != app.path {
                path = app.path
                icon.image = CueApp.icon(of: path)
            }
            icon.alphaValue = hidden ? 0.55 : 1
            name.alphaValue = hidden ? 0.7 : 1
            star.contentTintColor = l.soft
            star.isHidden = on || !liked || !searching
            alias.isHidden = on || own.isEmpty
            if !own.isEmpty { alias.draw(l, [own]) }
            aside.isHidden = on || !hidden || !searching
            aside.say("Hidden", l.soft)

            for b in [favorite, rename, hide] { b.isHidden = !on }
            guard on else {
                box.isHidden = true
                return
            }
            big.image = NSImage(systemSymbolName: liked ? "star.fill" : "star", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 13, weight: .semibold))
            big.contentTintColor = l.text
            favorite.rest = l.fill
            favorite.hover = l.fillHover
            favorite.setAccessibilityLabel(liked ? "Remove from Favorites" : "Add to Favorites")
            favorite.toolTip = liked ? "Remove from Favorites" : "Add to Favorites"
            rename.draw(l, own.isEmpty ? "Add alias" : own, filled: true)
            rename.toolTip = "A short name that finds this app"
            rename.setAccessibilityLabel(own.isEmpty ? "Add alias" : "Change alias, \(own)")
            hide.draw(l, hidden ? "Unhide" : "Hide", filled: true)
            for (b, c) in [(favorite, Control.favorite), (rename, .alias), (hide, .hide)] { b.edge = s.control == c && !typing ? l.text : nil }
            rename.isHidden = typing
            box.isHidden = !typing
            box.fill = l.fill
            box.edge = l.text
            if typing && field.superview !== box { box.addSubview(field) }
        }

        override func layout() {
            super.layout()
            placeIcon()
            let right: CGFloat
            if on {
                // The field takes the place of the button, with room to type.
                let typing = !box.isHidden
                right = fromRight([hide, typing ? box : rename, favorite], edge: 10, gap: 8, wide: typing ? 130 : nil)
                let high = field.fittingSize.height
                if typing { field.frame = CGRect(x: 9, y: (28 - high) / 2, width: 112, height: high) }
            } else { right = fromRight([alias, star, aside], edge: 14, gap: 9) }
            put(name, 50, CGSize(width: min(name.fittingSize.width, right - 50), height: name.fittingSize.height))
        }

        override var grown: Double { didSet { if grown != oldValue { placeIcon() } } }
        private func placeIcon() {
            let size = CGFloat(28 + 5 * grown)
            icon.frame = CGRect(x: 9 + (34 - size) / 2, y: mid - size / 2, width: size, height: size)
        }

        private func fromRight(_ views: [NSView], edge: CGFloat, gap: CGFloat, wide: CGFloat?) -> CGFloat {
            var right = bounds.width - edge
            for v in views {
                let width = v === box ? wide ?? 0 : max(v.fittingSize.width, v === hide ? 66 : v === rename ? 60 : 34)
                put(v, right - width, CGSize(width: width, height: 28))
                right -= width + gap
            }
            return right
        }
    }

    func draw(_ l: Look) {
        let s = launcher, all = s.yours, chosen = s.owned
        lay(all.map { Launcher.row + ($0.part.isEmpty ? 0 : Launcher.head) }, offset: s.ownScroll, { Row(s, field) }) { line, i in
            (line as? Row)?.draw(i, all[i], l, on: i == chosen)
        }
        if s.naming.isEmpty { return }
        field.textColor = l.text
        if field.stringValue != s.draft { field.stringValue = s.draft }
        (field.currentEditor() as? NSTextView)?.insertionPointColor = l.mark
    }
}
