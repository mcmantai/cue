import AppKit
import CueCore

/// The menu that ⌘K opens, in a small window of its own, since it may reach past Cue's. This view covers the launcher
/// while the menu is open, so that a click beside the menu closes it and does nothing else.
final class ActionsMenu: Box {
    /// Never has the keyboard, which stays with the launcher.
    private final class Sheet: NSPanel {
        override var canBecomeKey: Bool { false }
        override var canBecomeMain: Bool { false }
    }

    private let launcher: Launcher
    let sheet: NSPanel = Sheet(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    private let panel = Box(radius: 13)
    private var items: [Item] = [], rules: [Box] = []
    private var shown: [Action] = []

    init(_ launcher: Launcher) {
        self.launcher = launcher
        super.init(frame: .zero)
        sheet.isFloatingPanel = true
        sheet.hidesOnDeactivate = false
        sheet.isReleasedWhenClosed = false
        sheet.isOpaque = false
        sheet.backgroundColor = .clear
        sheet.hasShadow = true
        sheet.animationBehavior = .none
        sheet.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        sheet.contentView = panel
        isHidden = true
    }
    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) { launcher.send(.actions) }
    override func rightMouseDown(with event: NSEvent) { launcher.send(.actions) }
    override func scrollWheel(with event: NSEvent) {}

    func draw(_ l: Look) {
        let s = launcher
        guard s.menu, let i = s.target, let window else { close(); return }
        let app = s.apps[i], opening = isHidden
        isHidden = false
        panel.fill = l.panel
        panel.edge = l.edge
        if opening || shown != s.actions { build() }
        for (n, item) in items.enumerated() { item.draw(l, s.title(s.actions[n], app), on: n == s.action) }
        for r in rules { r.fill = l.line }
        sheet.appearance = window.appearance
        // It stays on the screen, whatever it is beside.
        let at = s.menuPlace, height = s.menuHeight
        var y = window.frame.maxY - at.y - height
        if let screen = window.screen { y = max(y, screen.visibleFrame.minY + 8) }
        sheet.setFrame(CGRect(x: window.frame.minX + at.x, y: y, width: Launcher.menuWidth, height: height), display: true)
        if sheet.parent == nil && window.isVisible {
            window.addChildWindow(sheet, ordered: .above)
            sheet.invalidateShadow()
        }
    }

    func close() {
        isHidden = true
        guard let parent = sheet.parent else { return }
        parent.removeChildWindow(sheet)
        sheet.orderOut(nil)
    }

    private func build() {
        for v in items + rules { v.removeFromSuperview() }
        rules = []
        shown = launcher.actions
        items = shown.enumerated().map { Item($0, $1, launcher) }
        let width = Launcher.menuWidth, pad = Launcher.menuPad
        var y = pad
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

    private final class Item: Press {
        private let n: Int, launcher: Launcher
        private let name = label(13, .medium), keys = label(12)

        init(_ n: Int, _ a: Action, _ launcher: Launcher) {
            self.n = n
            self.launcher = launcher
            super.init("", radius: 7) { launcher.send(.act(a)) }
            keys.stringValue = Launcher.keys(a).joined()
            fill(with: row([name.filling(), keys], gap: 8, left: 10, right: 10))
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
        }
        required init?(coder: NSCoder) { fatalError() }

        override func mouseMoved(with event: NSEvent) { launcher.send(.pointAction(n, NSEvent.mouseLocation)) }

        func draw(_ l: Look, _ title: String, on: Bool) {
            rest = on ? l.selected : nil
            hover = rest
            name.say(title, l.text)
            keys.textColor = l.soft
            setAccessibilityLabel(title)
            setAccessibilitySelected(on)
        }
    }
}
