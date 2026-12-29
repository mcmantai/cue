import AppKit
import CueCore

/// A rounded, coloured rectangle that measures from its top left.
class Box: NSView {
    var fill: NSColor? { didSet { needsDisplay = true } }
    var edge: NSColor? { didSet { needsDisplay = true } }
    var radius: CGFloat = 0 { didSet { needsDisplay = true } }

    convenience init(radius: CGFloat) {
        self.init(frame: .zero)
        self.radius = radius
    }
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        layer!.backgroundColor = fill?.cgColor
        layer!.cornerRadius = radius
        layer!.cornerCurve = .continuous
        layer!.borderColor = edge?.cgColor
        layer!.borderWidth = edge == nil ? 0 : 1
    }
}

/// One line, cut short with "…" when there is no room.
func label(_ size: CGFloat, _ weight: NSFont.Weight = .regular) -> NSTextField {
    let l = NSTextField(labelWithString: "")
    l.font = .systemFont(ofSize: size, weight: weight)
    l.lineBreakMode = .byTruncatingTail
    return l
}

/// Text that wraps.
final class Paragraph: NSTextField {
    convenience init(_ size: CGFloat) {
        self.init(wrappingLabelWithString: "")
        font = .systemFont(ofSize: size)
        isSelectable = false
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        setContentHuggingPriority(.init(1), for: .horizontal)
    }
    override func layout() {
        if preferredMaxLayoutWidth != bounds.width { preferredMaxLayoutWidth = bounds.width }
        super.layout()
    }
}

extension NSTextField {
    func say(_ text: String, _ color: NSColor) {
        if stringValue != text { stringValue = text }
        textColor = color
    }
}

extension NSView {
    /// Gives way to its neighbours, and takes the room they leave.
    func filling() -> Self {
        setContentHuggingPriority(.init(1), for: .horizontal)
        setContentCompressionResistancePriority(.init(249), for: .horizontal)
        (self as? NSStackView)?.setHuggingPriority(.init(1), for: .horizontal)
        return self
    }

    func fixed(width: CGFloat? = nil, height: CGFloat? = nil) -> Self {
        translatesAutoresizingMaskIntoConstraints = false
        if let width { widthAnchor.constraint(equalToConstant: width).isActive = true }
        if let height { heightAnchor.constraint(equalToConstant: height).isActive = true }
        return self
    }

    func fill(with view: NSView, _ inset: NSEdgeInsets = .init()) {
        view.translatesAutoresizingMaskIntoConstraints = false
        addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset.left),
            view.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -inset.right),
            view.topAnchor.constraint(equalTo: topAnchor, constant: inset.top),
            view.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -inset.bottom),
        ])
    }
}

func row(_ views: [NSView], gap: CGFloat = 0, left: CGFloat = 0, right: CGFloat = 0, height: CGFloat? = nil) -> NSStackView {
    let s = NSStackView(views: views)
    s.alignment = .centerY
    s.distribution = .fill
    s.spacing = gap
    s.edgeInsets = .init(top: 0, left: left, bottom: 0, right: right)
    return s.fixed(height: height)
}

extension NSStackView {
    /// Is no wider than what is in it.
    func hugging() -> Self {
        setHuggingPriority(.init(999), for: .horizontal)
        for v in arrangedSubviews { v.setContentHuggingPriority(.init(999), for: .horizontal) }
        return self
    }
}

/// Views below each other, each as wide as the column.
func column(_ views: [NSView], gap: CGFloat = 0) -> NSStackView {
    let s = NSStackView(views: views)
    s.orientation = .vertical
    s.alignment = .leading
    s.distribution = .fill
    s.spacing = gap
    for v in views { v.widthAnchor.constraint(equalTo: s.widthAnchor).isActive = true }
    return s
}

func rule() -> Box { Box(radius: 0).fixed(height: 1) }

/// A view that takes the room that is left.
func spacer() -> NSView {
    let v = NSView()
    for o in [NSLayoutConstraint.Orientation.horizontal, .vertical] {
        v.setContentHuggingPriority(.init(1), for: o)
        v.setContentCompressionResistancePriority(.init(1), for: o)
    }
    return v
}

/// An app's icon. macOS keeps Safari elsewhere, and would draw the arrow of a link on it.
func icon(of path: String) -> NSImage {
    path == App.repos.path ? reposIcon : NSWorkspace.shared.icon(forFile: URL(filePath: path).resolvingSymlinksInPath().path)
}

/// Keys drawn as keycaps.
final class Caps: NSStackView {
    private var keys: [String] = []

    convenience init(_ keys: [String] = []) {
        self.init(frame: .zero)
        spacing = 4
        setHuggingPriority(.required, for: .horizontal)
        set(keys)
    }

    private func set(_ new: [String]) {
        if new == keys { return }
        keys = new
        for v in arrangedSubviews { v.removeFromSuperview() }
        for key in keys {
            let text = label(12, .medium), cap = Box(radius: 5).fixed(height: 22)
            text.stringValue = key
            text.setContentCompressionResistancePriority(.required, for: .horizontal)
            text.translatesAutoresizingMaskIntoConstraints = false
            cap.addSubview(text)
            NSLayoutConstraint.activate([
                cap.widthAnchor.constraint(greaterThanOrEqualToConstant: 22),
                cap.widthAnchor.constraint(greaterThanOrEqualTo: text.widthAnchor, constant: 8),
                text.centerXAnchor.constraint(equalTo: cap.centerXAnchor),
                text.centerYAnchor.constraint(equalTo: cap.centerYAnchor),
            ])
            let tight = cap.widthAnchor.constraint(equalToConstant: 0)
            tight.priority = .defaultHigh
            tight.isActive = true
            addArrangedSubview(cap)
        }
    }

    func draw(_ l: Look, _ new: [String]? = nil) {
        if let new { set(new) }
        for case let cap as Box in arrangedSubviews {
            cap.fill = l.fill
            (cap.subviews.first as? NSTextField)?.textColor = l.text
        }
    }
}

/// Something to click, that lights up under the pointer.
class Press: Box {
    var act: () -> Void
    var rest: NSColor? { didSet { paint() } }
    var hover: NSColor? { didSet { paint() } }
    var enabled = true { didSet { alphaValue = enabled ? 1 : 0.4 } }
    private var inside = false { didSet { paint() } }

    init(_ name: String, radius: CGFloat, _ action: @escaping () -> Void) {
        act = action
        super.init(frame: .zero)
        self.radius = radius
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(name)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { fatalError() }

    private func paint() { fill = inside && enabled ? hover : rest }

    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseEntered(with event: NSEvent) { inside = true }
    override func mouseExited(with event: NSEvent) { inside = false }
    override func viewDidHide() { inside = false }
    override func viewWillMove(toWindow window: NSWindow?) { inside = false }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) { if bounds.contains(convert(event.locationInWindow, from: nil)) { fire() } }

    private func fire() { if enabled { act() } }
    override func accessibilityPerformPress() -> Bool { fire(); return enabled }
    override func isAccessibilityEnabled() -> Bool { enabled }

    // With Keyboard navigation on in System Settings, Tab reaches it and Space presses it.
    override var acceptsFirstResponder: Bool { enabled && NSApp.isFullKeyboardAccessEnabled }
    override var canBecomeKeyView: Bool { acceptsFirstResponder && !isHiddenOrHasHiddenAncestor }
    override func keyDown(with event: NSEvent) { if event.charactersIgnoringModifiers == " " { fire() } else { super.keyDown(with: event) } }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill() }
}

/// A button with a word on it, and the keys that do the same.
final class Button: Press {
    private let text: NSTextField
    private let caps: Caps

    init(_ name: String = "", height: CGFloat = 28, pad: CGFloat = 12, radius: CGFloat = 7, size: CGFloat = 13, weight: NSFont.Weight = .medium,
         keys: [String] = [], _ action: @escaping () -> Void) {
        text = label(size, weight)
        caps = Caps(keys)
        super.init(name, radius: radius, action)
        text.stringValue = name
        text.setContentCompressionResistancePriority(.required, for: .horizontal)
        text.setContentHuggingPriority(.required, for: .horizontal)
        fill(with: row(keys.isEmpty ? [text] : [text, caps], gap: 8, left: pad, right: pad).hugging())
        _ = fixed(height: height)
    }
    required init?(coder: NSCoder) { fatalError() }

    /// For a button wider than its word.
    func center() {
        text.alignment = .center
        text.setContentHuggingPriority(.init(1), for: .horizontal)
    }

    /// On a fill of its own, or on nothing until the pointer is over it.
    func draw(_ l: Look, _ name: String? = nil, filled: Bool = false, color: NSColor? = nil) {
        rest = filled ? l.fill : nil
        hover = filled ? l.fillHover : l.hover
        text.say(name ?? text.stringValue, color ?? (filled ? l.text : l.soft))
        if let name { setAccessibilityLabel(name) }
        caps.draw(l)
    }
}

/// Cue's Q. Its tail pulses unless it is still. Matches app/icon.swift.
final class Mark: NSView {
    private let ring = CAShapeLayer(), tail = CAShapeLayer()
    private let size: CGFloat
    private var still = true

    init(_ size: CGFloat) {
        self.size = size
        super.init(frame: CGRect(x: 0, y: 0, width: size, height: size))
        wantsLayer = true
        _ = fixed(width: size, height: size)
        let r = size * 0.379, mid = size * 0.47
        // Layers measure from the bottom, and the tail points down.
        ring.path = CGPath(ellipseIn: CGRect(x: mid - r, y: size - mid - r, width: r * 2, height: r * 2), transform: nil)
        let line = CGMutablePath()
        line.move(to: CGPoint(x: size * 0.59, y: size * 0.41))
        line.addLine(to: CGPoint(x: size * 0.924, y: size * 0.076))
        tail.path = line
        for l in [ring, tail] {
            l.fillColor = nil
            l.lineWidth = size * 0.167
            layer!.addSublayer(l)
        }
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        for l in [ring, tail] { l.contentsScale = window?.backingScaleFactor ?? 2 }
    }

    /// The tail alone, while the colour changes.
    func tint(_ color: NSColor) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        tail.strokeColor = color.cgColor
        CATransaction.commit()
    }

    func draw(_ l: Look, still: Bool = true) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ring.strokeColor = l.text.cgColor
        tail.strokeColor = l.mark.cgColor
        CATransaction.commit()
        if still == self.still { return }
        self.still = still
        tail.removeAnimation(forKey: "pulse")
        if still { return }
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 1
        pulse.toValue = 0.35
        pulse.duration = Launcher.pulse / 2
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        tail.add(pulse, forKey: "pulse")
    }
}

/// Views that scroll when there are too many to fit.
func scrolling(_ content: NSView, _ inset: NSEdgeInsets) -> NSScrollView {
    let s = NSScrollView()
    s.drawsBackground = false
    s.scrollerStyle = .overlay
    s.hasVerticalScroller = true
    s.automaticallyAdjustsContentInsets = false
    let doc = Box(radius: 0)
    doc.translatesAutoresizingMaskIntoConstraints = false
    doc.fill(with: content, inset)
    s.documentView = doc
    NSLayoutConstraint.activate([
        doc.leadingAnchor.constraint(equalTo: s.contentView.leadingAnchor),
        doc.trailingAnchor.constraint(equalTo: s.contentView.trailingAnchor),
        doc.topAnchor.constraint(equalTo: s.contentView.topAnchor),
    ])
    // As high as what is in it, while there is room.
    let whole = s.heightAnchor.constraint(equalTo: doc.heightAnchor)
    whole.priority = .init(240)
    whole.isActive = true
    return s
}

/// The way back to the page before.
final class Back: Press {
    private let chevron = NSImageView()

    init(_ s: Launcher) {
        super.init("Back", radius: 9) { s.send(.back) }
        chevron.image = NSImage(systemSymbolName: "chevron.left", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 16, weight: .semibold))
        fill(with: chevron)
        _ = fixed(width: 36, height: 36)
    }
    required init?(coder: NSCoder) { fatalError() }

    func draw(_ l: Look) {
        chevron.contentTintColor = l.soft
        hover = l.hover
    }
}

extension NSView {
    /// Has what is in it fade out at an edge where it goes on.
    func fade(_ on: (above: Bool, below: Bool)) {
        wantsLayer = true
        guard let layer, on.above || on.below, bounds.height > 0 else { self.layer?.mask = nil; return }
        let mask = layer.mask as? CAGradientLayer ?? CAGradientLayer(), h = bounds.height
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        mask.frame = bounds
        // From the top, whichever way the layer measures.
        let up = !layer.contentsAreFlipped()
        mask.startPoint = CGPoint(x: 0.5, y: up ? 1 : 0)
        mask.endPoint = CGPoint(x: 0.5, y: up ? 0 : 1)
        let solid = NSColor.black.cgColor, clear = NSColor.clear.cgColor
        mask.colors = [on.above ? clear : solid, solid, solid, on.below ? clear : solid]
        let part = Double(Launcher.fade / h), stops: [Double] = [0, part / 2, 1.0 - part, 1]
        mask.locations = stops.map { NSNumber(value: $0) }
        layer.mask = mask
        CATransaction.commit()
    }
}

/// A page other than the search: the way back and its name, and what is on it.
class PageView: NSView {
    let launcher: Launcher
    private let title = label(24, .semibold)
    let back: Back

    init(_ launcher: Launcher) {
        self.launcher = launcher
        back = Back(launcher)
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { fatalError() }

    func lay(_ body: [NSView], headed: Bool = true) {
        fill(with: column((headed ? [row([back, title.filling()], gap: 6, left: 14, right: 24, height: 62)] : []) + body))
    }

    /// How high the page is with everything on it in sight.
    var wanted: CGFloat {
        layoutSubtreeIfNeeded()
        return fittingSize.height.rounded(.up)
    }

    func draw(_ l: Look, _ name: String) {
        title.say(name, l.text)
        back.draw(l)
    }

    /// Draws what the launcher says now.
    func draw(_ l: Look) {}
}

/// A line in the middle of an empty page.
func aside(_ text: String, _ l: Look, _ more: [NSView] = []) -> NSView {
    let t = label(14)
    t.say(text, l.soft)
    let all = NSStackView(views: [t] + more), v = NSView()
    all.orientation = .vertical
    all.spacing = 14
    all.translatesAutoresizingMaskIntoConstraints = false
    v.addSubview(all)
    NSLayoutConstraint.activate([v.heightAnchor.constraint(greaterThanOrEqualToConstant: 110), all.centerXAnchor.constraint(equalTo: v.centerXAnchor), all.centerYAnchor.constraint(equalTo: v.centerYAnchor)])
    v.setContentHuggingPriority(.init(1), for: .vertical)
    return v
}
