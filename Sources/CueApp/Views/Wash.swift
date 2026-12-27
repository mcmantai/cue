import AppKit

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
