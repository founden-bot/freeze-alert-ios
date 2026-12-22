// Draws the App Store icon (1024 px, opaque, full bleed: iOS rounds the corners itself): a white drop with a snowflake cut into it,
// on the brand blue of waterdamagerepair.now (#0A78C2). Usage: swift make-icon.swift <out.png>
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let S: CGFloat = 1024
let blue = CGColor(srgbRed: 0x0A / 255, green: 0x78 / 255, blue: 0xC2 / 255, alpha: 1)
let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.setFillColor(blue)
ctx.fill(CGRect(x: 0, y: 0, width: S, height: S))

// The drop: a circle with a tip, drawn with y up.
let c = CGPoint(x: S / 2, y: 420), r: CGFloat = 280, tip = CGPoint(x: S / 2, y: 896)
let a = acos(r / (tip.y - c.y)) // where the lines from the tip touch the circle
let drop = CGMutablePath()
let right = CGPoint(x: c.x + r * sin(a), y: c.y + r * cos(a)), left = CGPoint(x: c.x - r * sin(a), y: right.y)
func toward(_ p: CGPoint, _ k: CGFloat) -> CGPoint { CGPoint(x: p.x + (tip.x - p.x) * k, y: p.y + (tip.y - p.y) * k) }
drop.move(to: tip)
drop.addCurve(to: left, control1: CGPoint(x: tip.x - 52, y: tip.y - 120), control2: toward(left, 0.42))
drop.addArc(center: c, radius: r, startAngle: .pi / 2 + a, endAngle: .pi / 2 - a + 2 * .pi, clockwise: false)
drop.addCurve(to: tip, control1: toward(right, 0.42), control2: CGPoint(x: tip.x + 52, y: tip.y - 120))
drop.closeSubpath()
// The outline in the same white rounds the tip.
ctx.setFillColor(white)
ctx.setStrokeColor(white)
ctx.setLineWidth(36)
ctx.setLineJoin(.round)
ctx.addPath(drop)
ctx.drawPath(using: .fillStroke)

// The snowflake: six arms, one pair of branches each.
ctx.setStrokeColor(blue)
ctx.setLineWidth(40)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
let arm: CGFloat = 186
for i in 0..<6 {
    let t = CGFloat(i) * .pi / 3 + .pi / 2
    func at(_ d: CGFloat, _ off: CGFloat = 0) -> CGPoint { CGPoint(x: c.x + d * cos(t) - off * sin(t), y: c.y + d * sin(t) + off * cos(t)) }
    ctx.move(to: c)
    ctx.addLine(to: at(arm))
    ctx.move(to: at(arm - 14, 62))
    ctx.addLine(to: at(arm - 76))
    ctx.addLine(to: at(arm - 14, -62))
}
ctx.strokePath()

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
precondition(CGImageDestinationFinalize(dest), "could not write \(out.path)")
print("wrote \(out.path)")
