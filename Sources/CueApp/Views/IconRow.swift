import AppKit
import CueCore

/// The favorites and the apps opened lately, as icons beside each other, with the selected app's name below them.
final class IconRow: Box {
    private let launcher: Launcher
    private let tiles: [Tile]
    private let name = label(15, .semibold)

    init(_ launcher: Launcher) {
        self.launcher = launcher
        tiles = (0..<8).map { Tile($0, launcher) }
        super.init(frame: .zero)
        for v in tiles + [name] { addSubview(v) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { fatalError() }

    private func icon(at event: NSEvent) -> Int? {
        let at = convert(event.locationInWindow, from: nil)
        return launcher.found.indices.first { launcher.tile($0).contains(at) }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseMoved(with event: NSEvent) {
        guard !launcher.menu, let i = icon(at: event) else { return }
        launcher.send(.point(i, NSEvent.mouseLocation))
    }
    private var pressed: Int?
    override func mouseDown(with event: NSEvent) { pressed = icon(at: event) }
    override func mouseUp(with event: NSEvent) { if let i = pressed, icon(at: event) == i { launcher.send(.launch(i)) } }
    override func rightMouseDown(with event: NSEvent) { if let i = icon(at: event) { launcher.send(.actionsFor(i)) } }

    func draw(_ l: Look) {
        let s = launcher
        guard s.inRow else { isHidden = true; return }
        // Icons that weren't there a moment ago are put in their place, not moved to it.
        let moving = !isHidden && !s.still
        isHidden = false
        for (i, tile) in tiles.enumerated() {
            tile.isHidden = !s.found.indices.contains(i)
            if !tile.isHidden { tile.draw(l, moving: moving) }
        }
        name.isHidden = s.found.isEmpty
        guard s.found.indices.contains(s.selected) else { return }
        name.say(s.title(s.found[s.selected]), l.text)
        // Below its icon, unless that would take it out of the window.
        let size = name.fittingSize, width = min(size.width, bounds.width - 40)
        let x = min(max(s.tile(s.selected).midX - width / 2, 18), bounds.width - 18 - width)
        name.frame = CGRect(x: x.rounded(), y: Launcher.tile.height + 11, width: width, height: size.height)
    }

    private final class Tile: Box {
        private let n: Int, launcher: Launcher
        private let picture = NSImageView(), dot = Box(radius: 2.5), badge = Box(radius: 7), number = label(12, .semibold)
        private var path = "", on = false

        init(_ n: Int, _ launcher: Launcher) {
            self.n = n
            self.launcher = launcher
            super.init(frame: .zero)
            radius = 18
            picture.imageScaling = .scaleProportionallyUpOrDown
            badge.addSubview(number)
            for v in [picture, dot, badge] { addSubview(v) }
            setAccessibilityElement(true)
            setAccessibilityRole(.button)
        }
        required init?(coder: NSCoder) { fatalError() }

        private var iconFrame: CGRect {
            let size: CGFloat = on ? 66 : 58
            return CGRect(x: (Launcher.tile.width - size) / 2, y: (Launcher.tile.height - size) / 2 - 1, width: size, height: size)
        }

        func draw(_ l: Look, moving: Bool) {
            let s = launcher, title = s.title(s.found[n]), was = on
            on = n == s.selected
            frame = s.tile(n)
            fill = on ? l.selected : nil
            let new = s.app(n)?.path ?? "", same = new == path
            if !same {
                path = new
                picture.image = CueApp.icon(of: new)
            }
            if moving && same && was != on {
                NSAnimationContext.runAnimationGroup { c in
                    c.duration = 0.25
                    c.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 1.4, 0.6, 1)
                    picture.animator().frame = iconFrame
                }
            } else if !same || was != on || picture.frame.isEmpty { picture.frame = iconFrame }
            dot.isHidden = !s.isOpen(n)
            dot.fill = l.text
            dot.frame = CGRect(x: (Launcher.tile.width - 5) / 2, y: Launcher.tile.height - 7, width: 5, height: 5)
            let key = s.number(n)
            badge.isHidden = key == nil
            badge.fill = l.panel
            badge.frame = CGRect(x: Launcher.tile.width - 23, y: 3, width: 20, height: 20)
            if let key {
                number.say("\(key)", l.text)
                let size = number.fittingSize
                number.frame = CGRect(x: (20 - size.width) / 2, y: (20 - size.height) / 2, width: size.width, height: size.height)
            }
            setAccessibilityLabel(s.isOpen(n) ? "\(title), open" : title)
            setAccessibilitySelected(on)
        }

        override func accessibilityPerformPress() -> Bool { launcher.send(.launch(n)); return true }
    }
}

/// The selected app's colour, as light that falls on the glass where the app is.
final class Wash: Box {
    private let light = CAGradientLayer()
    static let size = CGSize(width: 640, height: 380)

    init() {
        super.init(frame: .zero)
        light.type = .radial
        light.startPoint = CGPoint(x: 0.5, y: 0.5)
        light.endPoint = CGPoint(x: 1, y: 1)
        light.bounds = CGRect(origin: .zero, size: Self.size)
        light.opacity = 0
        layer!.addSublayer(light)
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// `at` is from the top left of the window.
    func draw(_ color: NSColor?, at: CGPoint, moving: Bool) {
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.35)
        if !moving { CATransaction.setDisableActions(true) }
        light.position = at
        light.opacity = color == nil ? 0 : 1
        if let color { light.colors = [0.50, 0.30, 0.09, 0].map { color.withAlphaComponent($0).cgColor } }
        light.locations = [0, 0.4, 0.75, 1]
        CATransaction.commit()
    }
}
