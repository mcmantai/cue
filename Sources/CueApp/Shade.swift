import AppKit

/// A colour in OKLab, where the way from one to another doesn't pass through grey.
struct Shade: Equatable {
    /// How light it is, and how far to red or green and to yellow or blue.
    var lab: SIMD3<Double>

    init(lab: SIMD3<Double>) { self.lab = lab }

    init(_ hex: UInt32) {
        func linear(_ n: UInt32) -> Double {
            let c = Double(hex >> n & 0xff) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let r = linear(16), g = linear(8), b = linear(0)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        lab = SIMD3(0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
                    1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
                    0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s)
    }

    var color: NSColor {
        func cube(_ x: Double) -> Double { x * x * x }
        let l = cube(lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z)
        let m = cube(lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z)
        let s = cube(lab.x - 0.0894841775 * lab.y - 1.291485548 * lab.z)
        func seen(_ c: Double) -> CGFloat {
            let c = max(0, c)
            return CGFloat(min(1, c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055))
        }
        return NSColor(srgbRed: seen(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
                       green: seen(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
                       blue: seen(-0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s), alpha: 1)
    }

    /// An icon's colour as it should glow: never weak, and on dark glass yellow leans to gold, since dark yellow is olive.
    /// Most colours stay as they are.
    static func glowing(_ hex: UInt32, dark: Bool) -> Shade {
        let own = Shade(hex), strength = (own.lab.y * own.lab.y + own.lab.z * own.lab.z).squareRoot()
        if strength < 0.03 { return own }
        var hue = atan2(own.lab.z, own.lab.y) * 180 / .pi
        if hue < 0 { hue += 360 }
        let yellow = hue > 72 && hue < 116
        let weak = strength < 0.11 || (yellow && own.lab.x < 0.68)
        if !weak && !(yellow && dark) { return own }
        if yellow && dark { hue -= (hue - 72) * 0.9 * min(1, (116 - hue) / 10) }
        let c = weak ? max(strength, 0.115) : strength
        return Shade(lab: SIMD3(weak ? max(own.lab.x, 0.72) : own.lab.x, c * cos(hue * .pi / 180), c * sin(hue * .pi / 180)))
    }
}
