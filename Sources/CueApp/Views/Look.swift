import AppKit

private func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xff) / 255, green: CGFloat(hex >> 8 & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
}

/// Black, white and the greys between. The launcher adds one colour, the selected app's own. Red is for
/// saying that something went wrong.
struct Look {
    /// Lies over the glass.
    var glass: NSColor
    var text: NSColor, soft: NSColor, line: NSColor, selected: NSColor, hover: NSColor
    var fill: NSColor, fillHover: NSColor, raised: NSColor
    /// A menu over the window, and its edge. Solid, so that nothing shows through.
    var panel: NSColor, edge: NSColor
    var onText: NSColor, bad: NSColor
    /// The tail of the Q and the caret, and the key that opens the selected app.
    var mark: NSColor, key: NSColor, onKey: NSColor

    /// The colours to draw with. The desktop shows through them, unless macOS was asked for less transparency.
    init(dark: Bool, opaque: Bool) {
        self = dark ? Self.dark : Self.light
        if opaque { return }
        if dark {
            glass = rgb(0x1c1c1e, 0.66)
            soft = rgb(0xffffff, 0.80); line = rgb(0xffffff, 0.09); selected = rgb(0xffffff, 0.10); hover = rgb(0xffffff, 0.04)
            fill = rgb(0xffffff, 0.05); fillHover = rgb(0xffffff, 0.10); raised = rgb(0xffffff, 0.08)
        } else {
            glass = rgb(0xe6e6e6, 0.42)
            soft = rgb(0x000000, 0.86); line = rgb(0x000000, 0.30); selected = rgb(0x000000, 0.22); hover = rgb(0x000000, 0.08)
            fill = rgb(0x9a9a9a, 0.45); fillHover = rgb(0x8a8a8a, 0.60); raised = rgb(0xffffff, 0.95)
        }
    }

    private static let dark = Look(
        glass: rgb(0x222222, 0.92),
        text: rgb(0xffffff), soft: rgb(0xc2c2c2), line: rgb(0xffffff, 0.04), selected: rgb(0xffffff, 0.055), hover: rgb(0xffffff, 0.018),
        fill: rgb(0xffffff, 0.045), fillHover: rgb(0xffffff, 0.08), raised: rgb(0x6e6e6e),
        panel: rgb(0x353535), edge: rgb(0x5a5a5a), onText: rgb(0x000000), bad: rgb(0xff9087),
        mark: rgb(0xffffff), key: rgb(0x6e6e6e), onKey: rgb(0xffffff))

    private static let light = Look(
        glass: rgb(0xffffff, 0.94),
        text: rgb(0x000000), soft: rgb(0x555555), line: rgb(0x000000, 0.30), selected: rgb(0x000000, 0.22), hover: rgb(0x000000, 0.08),
        fill: rgb(0x000000, 0.16), fillHover: rgb(0x000000, 0.24), raised: rgb(0xffffff),
        panel: rgb(0xffffff), edge: rgb(0xc8c8c8), onText: rgb(0xffffff), bad: rgb(0xb3261e),
        mark: rgb(0x000000), key: rgb(0xd0d0d0), onKey: rgb(0x000000))

    /// With an app's colour in it, or as it is when the app has none. Names stay black or white.
    func accented(_ color: UInt32, dark: Bool) -> Look {
        if color == 0 { return self }
        let c = rgb(color)
        var l = self
        l.selected = dark ? rgb(0x2a2a2a).blended(withFraction: 0.30, of: c)! : rgb(0xffffff).blended(withFraction: 0.32, of: c)!
        l.mark = dark ? c : c.blended(withFraction: 0.18, of: rgb(0x000000))!
        l.key = c
        l.onKey = rgb(0x000000)
        return l
    }
}

extension Look {
    private init(glass: NSColor, text: NSColor, soft: NSColor, line: NSColor, selected: NSColor, hover: NSColor, fill: NSColor, fillHover: NSColor,
                 raised: NSColor, panel: NSColor, edge: NSColor, onText: NSColor, bad: NSColor, mark: NSColor, key: NSColor, onKey: NSColor) {
        self.glass = glass; self.text = text; self.soft = soft; self.line = line; self.selected = selected; self.hover = hover
        self.fill = fill; self.fillHover = fillHover; self.raised = raised; self.panel = panel; self.edge = edge
        self.onText = onText; self.bad = bad; self.mark = mark; self.key = key; self.onKey = onKey
    }
}
