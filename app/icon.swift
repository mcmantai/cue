// Draws icon.icns, a black Q on a white tile, and docs/icon.png: swift app/icon.swift
import AppKit

let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let set = NSTemporaryDirectory() + "cue.iconset"
try? FileManager.default.createDirectory(atPath: set, withIntermediateDirectories: true)

func draw(_ px: Int, _ name: String) {
    let c = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)

    // The tile, with a thin edge so that it shows on white.
    let edge: CGFloat = px <= 64 ? 16 : 6
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    c.addPath(CGPath(roundedRect: tile, cornerWidth: 186, cornerHeight: 186, transform: nil))
    c.setFillColor(gray: 0.80, alpha: 1); c.fillPath()
    c.addPath(CGPath(roundedRect: tile.insetBy(dx: edge, dy: edge), cornerWidth: 186 - edge, cornerHeight: 186 - edge, transform: nil))
    c.setFillColor(gray: 1, alpha: 1); c.fillPath()

    // The Q: a ring, and a tail that crosses it. Matches `mark` in src/ui/update.blood.
    // The smallest sizes get a longer tail and a smaller ring, or it reads as an "a".
    let tiny = px <= 32
    let mid = tiny ? CGPoint(x: 470, y: 554) : CGPoint(x: 496, y: 528)
    let r: CGFloat = tiny ? 188 : 198
    c.setStrokeColor(gray: 0, alpha: 1)
    c.setLineWidth(88)
    c.strokeEllipse(in: CGRect(x: mid.x - r, y: mid.y - r, width: r * 2, height: r * 2))
    c.move(to: CGPoint(x: 560, y: 464)); c.addLine(to: tiny ? CGPoint(x: 784, y: 240) : CGPoint(x: 734, y: 290))
    c.strokePath()

    let png = NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
    try! png.write(to: URL(fileURLWithPath: "\(set)/\(name).png"))
    if name == "icon_128x128@2x" { try! png.write(to: app.appendingPathComponent("../docs/icon.png")) }
}

for s in [16, 32, 128, 256, 512] { draw(s, "icon_\(s)x\(s)"); draw(s * 2, "icon_\(s)x\(s)@2x") }
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", set, "-o", app.path + "/icon.icns"]
try! p.run(); p.waitUntilExit()
