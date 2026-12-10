import AppKit
import CoreGraphics

let S: CGFloat = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
func c(_ h: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a)
}
// Flip so y grows downward like a screen.
ctx.translateBy(x: 0, y: S); ctx.scaleBy(x: 1, y: -1)

// Background: deep indigo with a softer glow toward the top.
ctx.setFillColor(c(0x221D55)); ctx.fill(CGRect(x: 0, y: 0, width: S, height: S))
let glow = CGGradient(colorsSpace: cs, colors: [c(0x3C3489), c(0x221D55)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 330), startRadius: 0, endCenter: CGPoint(x: 512, y: 330), endRadius: 640, options: [])

// One coin seen from the side: a thick slab with an elliptical top.
let coinW: CGFloat = 220, coinH: CGFloat = 54, topH: CGFloat = 70
func coin(cx: CGFloat, bottom: CGFloat) {
    let left = cx - coinW / 2
    // Side
    let side = CGMutablePath()
    side.addRect(CGRect(x: left, y: bottom - coinH, width: coinW, height: coinH))
    side.addEllipse(in: CGRect(x: left, y: bottom - topH / 2, width: coinW, height: topH))
    ctx.addPath(side); ctx.setFillColor(c(0xC97A12)); ctx.fillPath()
    // Ridges on the side
    ctx.setFillColor(c(0xA8620A))
    var x = left + 18
    while x < left + coinW - 12 {
        ctx.fill(CGRect(x: x, y: bottom - coinH + 22, width: 7, height: coinH - 4))
        x += 22
    }
    // Top face
    let top = CGRect(x: left, y: bottom - coinH - topH / 2, width: coinW, height: topH)
    ctx.setFillColor(c(0xFFC94A)); ctx.fillEllipse(in: top)
    ctx.setFillColor(c(0xF2A91F)); ctx.fillEllipse(in: top.insetBy(dx: 26, dy: 9))
    ctx.setFillColor(c(0xFFD86B)); ctx.fillEllipse(in: top.insetBy(dx: 40, dy: 14))
}
func stack(cx: CGFloat, count: Int, base: CGFloat = 860) {
    for i in 0..<count { coin(cx: cx, bottom: base - CGFloat(i) * (coinH + 4)) }
}
// Shadow under the stacks
ctx.setFillColor(c(0x15113A, 0.9))
ctx.fillEllipse(in: CGRect(x: 120, y: 840, width: 784, height: 70))
stack(cx: 270, count: 4)
stack(cx: 754, count: 6)
stack(cx: 512, count: 8, base: 875)

// Sparkle: a four-point star, top right.
func sparkle(_ p: CGPoint, _ r: CGFloat, _ color: CGColor) {
    let path = CGMutablePath()
    let k = r * 0.22
    path.move(to: CGPoint(x: p.x, y: p.y - r))
    path.addQuadCurve(to: CGPoint(x: p.x + r, y: p.y), control: CGPoint(x: p.x + k, y: p.y - k))
    path.addQuadCurve(to: CGPoint(x: p.x, y: p.y + r), control: CGPoint(x: p.x + k, y: p.y + k))
    path.addQuadCurve(to: CGPoint(x: p.x - r, y: p.y), control: CGPoint(x: p.x - k, y: p.y + k))
    path.addQuadCurve(to: CGPoint(x: p.x, y: p.y - r), control: CGPoint(x: p.x - k, y: p.y - k))
    ctx.addPath(path); ctx.setFillColor(color); ctx.fillPath()
}
sparkle(CGPoint(x: 800, y: 230), 84, c(0xFFE9A8))
sparkle(CGPoint(x: 236, y: 330), 40, c(0x9FE1CB))
sparkle(CGPoint(x: 690, y: 120), 30, c(0xED93B1))

let img = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: img)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
