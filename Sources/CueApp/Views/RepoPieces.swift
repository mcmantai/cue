import AppKit
import CueCore

/// The icon of Repos: a folder on a tile, as large as an app's icon is with the space around it.
let reposIcon = NSImage(size: CGSize(width: 64, height: 64), flipped: true) { _ in
    NSColor(srgbRed: 0.427, green: 0.486, blue: 0.961, alpha: 1).setFill()
    NSBezierPath(roundedRect: CGRect(x: 6, y: 6, width: 52, height: 52), xRadius: 12.5, yRadius: 12.5).fill()
    NSColor.white.setFill()
    folder(CGRect(x: 16.5, y: 19.5, width: 31, height: 25), radius: 3.6).fill()
    return true
}

/// A repo's folder, in the repo's own colour. Its front is lighter.
@MainActor func folderIcon(_ color: UInt32) -> NSImage {
    if let image = folders[color] { return image }
    let image = NSImage(size: CGSize(width: 64, height: 64), flipped: true) { _ in
        NSColor(srgbRed: CGFloat(color >> 16 & 0xff) / 255, green: CGFloat(color >> 8 & 0xff) / 255, blue: CGFloat(color & 0xff) / 255, alpha: 1).setFill()
        let shape = folder(CGRect(x: 6, y: 12, width: 52, height: 41), radius: 7)
        shape.fill()
        shape.addClip()
        NSColor.white.withAlphaComponent(0.28).setFill()
        NSBezierPath(rect: CGRect(x: 6, y: 26, width: 52, height: 27)).fill()
        return true
    }
    folders[color] = image
    return image
}
@MainActor private var folders: [UInt32: NSImage] = [:]

/// Where an app that repos open in is, or nil when it isn't on this Mac.
func whereIs(_ app: Opener) -> URL? {
    if app.id.hasPrefix("/") { return FileManager.default.fileExists(atPath: app.id) ? URL(filePath: app.id) : nil }
    return NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.id)
}

/// A folder with its tab at the top left.
private nonisolated func folder(_ r: CGRect, radius: CGFloat) -> NSBezierPath {
    let tab = r.height * 0.14, path = NSBezierPath()
    path.appendRoundedRect(CGRect(x: r.minX, y: r.minY + tab, width: r.width, height: r.height - tab), xRadius: radius, yRadius: radius)
    path.appendRoundedRect(CGRect(x: r.minX, y: r.minY, width: r.width * 0.46, height: r.height * 0.6), xRadius: radius, yRadius: radius)
    path.windingRule = .nonZero
    return path
}

/// What the selected repo can be opened with, side by side. The chosen one says what it is.
final class Tools: Box {
    private let launcher: Launcher
    private var buttons: [One] = [], shown: [Tool] = []
    /// The row it is on.
    var index = 0

    init(_ launcher: Launcher) {
        self.launcher = launcher
        super.init(frame: .zero)
        radius = 10
    }
    required init?(coder: NSCoder) { fatalError() }

    /// How large it is with everything in it.
    var size: CGSize { CGSize(width: buttons.reduce(4) { $0 + $1.wide + 2 }, height: 34) }

    func draw(_ l: Look) {
        let s = launcher
        fill = l.fill
        if shown != s.tools {
            shown = s.tools
            for b in buttons { b.removeFromSuperview() }
            buttons = shown.enumerated().map { n, t in One(t) { [unowned self] in s.send(.pointTool(index, n, $0)) } _: { s.send(.useTool(t)) } }
            for b in buttons { addSubview(b) }
        }
        var x: CGFloat = 3
        for (n, b) in buttons.enumerated() {
            b.draw(l, s.word(shown[n]), on: n == s.tool)
            b.frame = CGRect(x: x, y: 3, width: b.wide, height: 28)
            x += b.wide + 2
        }
    }

    private final class One: Press {
        private let icon = NSImageView(), name = label(13, .semibold), point: (CGPoint) -> Void
        private(set) var wide: CGFloat = 32

        init(_ t: Tool, _ point: @escaping (CGPoint) -> Void, _ act: @escaping () -> Void) {
            self.point = point
            super.init("", radius: 7, act)
            icon.image = NSImage(systemSymbolName: Self.symbol(t), accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 12, weight: .semibold))
            for v in [icon, name] { addSubview(v) }
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
        }
        required init?(coder: NSCoder) { fatalError() }

        private static func symbol(_ t: Tool) -> String {
            switch t {
            case .editor: "chevron.left.forwardslash.chevron.right"
            case .terminal: "terminal"
            case .web: "arrow.triangle.branch"
            case .finder: "folder"
            }
        }

        override func mouseMoved(with event: NSEvent) { point(NSEvent.mouseLocation) }

        func draw(_ l: Look, _ word: String, on: Bool) {
            rest = on ? l.raised : nil
            hover = on ? l.raised : l.hover
            icon.contentTintColor = l.text
            name.say("\(word) ↩", l.text)
            name.isHidden = !on
            toolTip = word
            setAccessibilityLabel(word)
            setAccessibilitySelected(on)
            // The name of a server may be long.
            var size = name.fittingSize
            size.width = min(size.width, 170)
            wide = on ? 33 + size.width : 32
            icon.frame = CGRect(x: on ? 7 : 6, y: 4, width: 20, height: 20)
            name.frame = CGRect(x: 29, y: ((28 - size.height) / 2).rounded(), width: size.width, height: size.height)
        }
    }
}
