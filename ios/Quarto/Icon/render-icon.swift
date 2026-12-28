// Draws Quarto's app icon: four spines on a shelf, Slipbox pulled out.
// Run from ios/Quarto:  swift Icon/render-icon.swift
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

struct Palette { var bg: CGColor?; var tracker, margin, marginLine, design, slipbox, slip: CGColor }

let light = Palette(bg: rgb(0x1F1D1A), tracker: rgb(0x3F6B56), margin: rgb(0xF6F3EC), marginLine: rgb(0xB86A4B),
                    design: rgb(0x2F4A63), slipbox: rgb(0xB23A22), slip: rgb(0xFBF9F4))
let dark = Palette(bg: nil, tracker: rgb(0x2E5444), margin: rgb(0x2B2925), marginLine: rgb(0xD58A6A),
                   design: rgb(0x2A4258), slipbox: rgb(0x8E3220), slip: rgb(0xE9E2D6))
let tinted = Palette(bg: nil, tracker: rgb(0x8A8A8A), margin: rgb(0xF2F2F2), marginLine: rgb(0xB0B0B0),
                     design: rgb(0x6A6A6A), slipbox: rgb(0xC8C8C8), slip: rgb(0xFFFFFF))

func draw(_ p: Palette, to path: String) {
    let size = 1024
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: p.bg == nil ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue)!
    if let bg = p.bg { ctx.setFillColor(bg); ctx.fill(CGRect(x: 0, y: 0, width: size, height: size)) }
    // Spines from the left: Tracker, Margin, Design Accessibly, then Slipbox pulled out.
    let top: CGFloat = 196, bottom: CGFloat = 828, h = bottom - top
    let y = CGFloat(size) - bottom
    let spine: CGFloat = 118, gap: CGFloat = 10, x0: CGFloat = 196
    let cols: [(CGColor, CGFloat)] = [(p.tracker, spine), (p.margin, spine), (p.design, spine), (p.slipbox, 632 - 3 * spine - 3 * gap)]
    var x = x0
    for (i, (c, w)) in cols.enumerated() {
        let r = CGRect(x: x, y: y, width: w, height: h)
        ctx.setFillColor(c)
        ctx.addPath(CGPath(roundedRect: r, cornerWidth: 14, cornerHeight: 14, transform: nil)); ctx.fillPath()
        if i == 1 { ctx.setFillColor(p.marginLine); ctx.fill(CGRect(x: x + 14, y: y, width: 6, height: h)) }
        if i == 3 {
            // Two slips standing out of the open drawer.
            ctx.saveGState()
            ctx.translateBy(x: x + w / 2, y: y + h - 150)
            ctx.rotate(by: 0.10); ctx.setFillColor(p.slip.copy(alpha: 0.85)!)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -60, y: -70, width: 120, height: 134), cornerWidth: 12, cornerHeight: 12, transform: nil)); ctx.fillPath()
            ctx.rotate(by: -0.10); ctx.translateBy(x: 8, y: -6); ctx.setFillColor(p.slip)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -60, y: -70, width: 120, height: 134), cornerWidth: 12, cornerHeight: 12, transform: nil)); ctx.fillPath()
            ctx.restoreGState()
        }
        x += w + gap
    }
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(dest)
}

let dir = "Quarto/Resources/QuartoAssets.xcassets/QuartoIcon.appiconset/"
draw(light, to: dir + "QuartoIcon.png")
draw(dark, to: dir + "QuartoIcon-Dark.png")
draw(tinted, to: dir + "QuartoIcon-Tinted.png")
