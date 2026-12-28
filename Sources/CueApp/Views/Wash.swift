import AppKit
import CueCore

/// The selected app's colour, as light that falls on the glass where the app is. Two lights, of which one follows the
/// other, so that the colours mix on the way.
final class Wash: Box {
    private let trail = CAGradientLayer(), lead = CAGradientLayer()
    static let size = CGSize(width: 640, height: 380)

    init() {
        super.init(frame: .zero)
        for light in [trail, lead] {
            light.type = .radial
            light.startPoint = CGPoint(x: 0.5, y: 0.5)
            light.endPoint = CGPoint(x: 1, y: 1)
            light.locations = [0, 0.4, 0.75, 1]
            layer!.addSublayer(light)
        }
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func draw(_ g: Glide) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // From the middle of the icon, and a little brighter there.
        let e: Double = g.spread, x: Double = 37 + (g.x.x - 37) * e
        put(trail, x, g.trail.x, g.before, e, reach: g.reach)
        put(lead, x, g.lead.x, g.color, e, reach: 0)
        for light in [trail, lead] { light.opacity = Float(min(1, max(0, g.glow.x))) }
        CATransaction.commit()
    }

    private func put(_ light: CAGradientLayer, _ x: Double, _ y: Double, _ shade: Shade, _ spread: Double, reach: Double) {
        let size: Double = 0.1 + 0.9 * spread, more: Double = 1 + 0.75 * (1 - spread), color = shade.color
        light.bounds = CGRect(x: 0, y: 0, width: Double(Self.size.width) * size, height: Double(Self.size.height) * size + reach * 2)
        light.position = CGPoint(x: x, y: y)
        let steps: [Double] = [0.37, 0.22, 0.07, 0]
        light.colors = steps.map { step in
            // One over the other, the two are as strong as one of that would be.
            let clear: Double = 1 - min(0.8, step * more)
            return color.withAlphaComponent(CGFloat(1 - clear.squareRoot())).cgColor
        }
    }
}

/// The highlight behind what is selected. It lies below the list, and is cut off and fades out with it.
final class Band: Box {
    private let bar = Box(radius: 12)

    init() {
        super.init(frame: .zero)
        layer!.masksToBounds = true
        addSubview(bar)
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func draw(_ g: Glide, _ color: NSColor) {
        bar.fill = color
        bar.alphaValue = min(1, max(0, g.seen.x))
        let high = CGFloat(g.high.x), y = CGFloat(g.band.x) - high / 2 - frame.minY
        bar.frame = CGRect(x: 0, y: y, width: bounds.width, height: high)
    }
}

/// A picture of the page before, while it goes.
final class Leaving: NSImageView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func take(_ page: NSView) {
        guard let rep = page.bitmapImageRepForCachingDisplay(in: page.bounds) else { image = nil; return }
        page.cacheDisplay(in: page.bounds, to: rep)
        let picture = NSImage(size: page.bounds.size)
        picture.addRepresentation(rep)
        image = picture
        imageScaling = .scaleNone
        setFrameSize(page.bounds.size)
        setAccessibilityElement(false)
    }
}
