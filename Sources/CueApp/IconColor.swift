import AppKit

/// The colour an app's icon is known by, as 0xRRGGBB, light enough for black text. 0 for an icon in greys.
func iconColor(_ icon: NSImage) -> UInt32 {
    let side = 32, hues = 24
    guard let c = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0 }
    var box = CGRect(x: 0, y: 0, width: side, height: side)
    guard let image = icon.cgImage(forProposedRect: &box, context: nil, hints: nil), let data = c.data else { return 0 }
    c.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
    let px = data.assumingMemoryBound(to: UInt8.self)

    // Strong colours count for more, so that a white icon with a red band is red.
    var weight = [Double](repeating: 0, count: hues), sum = [SIMD3<Double>](repeating: .zero, count: hues)
    var all = 0.0, solid = 0.0
    for i in 0..<side * side where px[i * 4 + 3] >= 200 {
        solid += 1
        let rgb = SIMD3(Double(px[i * 4]), Double(px[i * 4 + 1]), Double(px[i * 4 + 2])) / 255
        let top = rgb.max(), range = top - rgb.min()
        if top < 0.2 || range / top < 0.25 { continue }
        let hue = top == rgb.x ? ((rgb.y - rgb.z) / range + 6).truncatingRemainder(dividingBy: 6)
            : top == rgb.y ? (rgb.z - rgb.x) / range + 2 : (rgb.x - rgb.y) / range + 4
        let w = range * range, h = Int(hue / 6 * Double(hues)) % hues
        weight[h] += w
        all += w
        sum[h] += rgb * w
    }
    if solid == 0 || all / solid < 0.004 { return 0 }

    // The strongest hue with its neighbours, since one colour often lies across two of them.
    func near(_ h: Int) -> [Int] { [h, (h + 1) % hues, (h + hues - 1) % hues] }
    func most(_ h: Int) -> Double { near(h).reduce(0) { $0 + weight[$1] } }
    let best = (0..<hues).max { most($0) < most($1) }!
    return lit(near(best).reduce(SIMD3<Double>.zero) { $0 + sum[$1] } / most(best))
}

/// A colour as 0xRRGGBB, made light enough for black text.
func lit(_ color: SIMD3<Double>) -> UInt32 {
    var rgb = color
    for _ in 0..<20 {
        if 0.2126 * pow(rgb.x, 2.2) + 0.7152 * pow(rgb.y, 2.2) + 0.0722 * pow(rgb.z, 2.2) >= 0.3 { break }
        rgb += (1 - rgb) * 0.08
    }
    let out = SIMD3<UInt32>((rgb * 255).rounded(.toNearestOrAwayFromZero))
    return out.x << 16 | out.y << 8 | out.z
}
