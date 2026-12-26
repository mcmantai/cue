import AppKit
import CueCore

/// The menu that ⌘K opens. Covers the launcher, so that clicks meant for the menu don't reach what is behind it.
final class ActionsMenu: Box {
    private let launcher: Launcher
    private let panel = Box(radius: 12), title = label(12)
    private var items: [Item] = [], rules: [Box] = []
    private var shown: [Action] = []

    init(_ launcher: Launcher) {
        self.launcher = launcher
        super.init(frame: .zero)
        let shadow = NSShadow()
        shadow.shadowBlurRadius = 18
        shadow.shadowOffset = CGSize(width: 0, height: -6)
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
        panel.shadow = shadow
        panel.addSubview(title)
        addSubview(panel)
        isHidden = true
    }
    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if !panel.frame.contains(convert(event.locationInWindow, from: nil)) { launcher.send(.actions) }
    }
    override func scrollWheel(with event: NSEvent) {}

    func draw(_ l: Look) {
        let s = launcher
        guard s.menu, let i = s.target else { isHidden = true; return }
        let app = s.apps[i], opening = isHidden
        isHidden = false
        panel.fill = l.panel
        panel.edge = l.edge
        title.say(app.name, l.soft)
        if opening || shown != s.actions { build() }
        for (n, item) in items.enumerated() { item.draw(l, s.title(s.actions[n], app), on: n == s.action) }
        for r in rules { r.fill = l.line }
        needsLayout = true
    }

    private func build() {
        for v in items + rules { v.removeFromSuperview() }
        rules = []
        shown = launcher.actions
        items = shown.enumerated().map { Item($0, $1, launcher) }
        let width = Launcher.menuWidth, pad = Launcher.menuPad
        title.frame = CGRect(x: pad + 8, y: pad + 5, width: width - pad * 2 - 16, height: 16)
        var y = pad + Launcher.menuTitle
        for (n, item) in items.enumerated() {
            if launcher.parted(n) {
                let r = Box(frame: CGRect(x: pad + 4, y: y + 6, width: width - pad * 2 - 8, height: 1))
                rules.append(r)
                panel.addSubview(r)
                y += Launcher.menuGap
            }
            item.frame = CGRect(x: pad, y: y, width: width - pad * 2, height: Launcher.menuItem)
            panel.addSubview(item)
            y += Launcher.menuItem
        }
    }

    override func layout() {
        super.layout()
        let height = launcher.menuHeight
        panel.frame = CGRect(x: bounds.width - 12 - Launcher.menuWidth, y: bounds.height - Launcher.menuRise - height, width: Launcher.menuWidth, height: height)
    }

    private final class Item: Press {
        private let n: Int, launcher: Launcher
        private let name = label(13, .medium), caps: Caps

        init(_ n: Int, _ a: Action, _ launcher: Launcher) {
            self.n = n
            self.launcher = launcher
            caps = Caps(Launcher.keys(a))
            super.init("", radius: 7) { launcher.send(.act(a)) }
            fill(with: row([name.filling(), caps], gap: 8, left: 8, right: 6))
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
        }
        required init?(coder: NSCoder) { fatalError() }

        override func mouseMoved(with event: NSEvent) { launcher.send(.pointAction(n, NSEvent.mouseLocation)) }

        func draw(_ l: Look, _ title: String, on: Bool) {
            rest = on ? l.selected : nil
            hover = rest
            name.say(title, l.text)
            caps.draw(l)
            setAccessibilityLabel(title)
            setAccessibilitySelected(on)
        }
    }
}
