// Draws the App Store icon (1024 px, opaque, full bleed: iOS rounds the corners itself) from the brand mark in
// apps/app/public/brand/icon.svg: a dark SIM card with a lime contact chip on the lime tile, on its 64-unit grid.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let s = CGFloat(size) / 64.0
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
// Flip to SVG coordinates (origin top-left).
ctx.translateBy(x: 0, y: CGFloat(size))
ctx.scaleBy(x: 1, y: -1)
let lime = CGColor(srgbRed: 0xCD / 255, green: 0xFD / 255, blue: 0x02 / 255, alpha: 1)
let dark = CGColor(srgbRed: 0x0E / 255, green: 0x33 / 255, blue: 0x20 / 255, alpha: 1)
ctx.setFillColor(lime)
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

// The mark is drawn 12% larger than in the 64-unit favicon, centred, so it reads well at home-screen size.
let k: CGFloat = 1.12
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: (32 + (x - 32) * k) * s, y: (32 + (y - 32) * k) * s) }
let r: CGFloat = 3.5
let sim = CGMutablePath()
sim.move(to: p(22.5, 13))
sim.addLine(to: p(38, 13))
sim.addLine(to: p(45, 20))
sim.addLine(to: p(45, 47.5))
sim.addArc(tangent1End: p(45, 51), tangent2End: p(41.5, 51), radius: r * k * s)
sim.addLine(to: p(22.5, 51))
sim.addArc(tangent1End: p(19, 51), tangent2End: p(19, 47.5), radius: r * k * s)
sim.addLine(to: p(19, 16.5))
sim.addArc(tangent1End: p(19, 13), tangent2End: p(22.5, 13), radius: r * k * s)
sim.closeSubpath()
ctx.addPath(sim)
ctx.setFillColor(dark)
ctx.fillPath()

let chipOrigin = p(25.5, 21)
let chip = CGPath(roundedRect: CGRect(x: chipOrigin.x, y: chipOrigin.y, width: 13 * k * s, height: 15 * k * s),
                  cornerWidth: 2 * k * s, cornerHeight: 2 * k * s, transform: nil)
ctx.addPath(chip)
ctx.setFillColor(lime)
ctx.fillPath()

ctx.setStrokeColor(dark)
ctx.setLineWidth(1.8 * k * s)
ctx.move(to: p(25.5, 28.5)); ctx.addLine(to: p(38.5, 28.5))
ctx.move(to: p(32, 21)); ctx.addLine(to: p(32, 36))
ctx.strokePath()

let image = ctx.makeImage()!
let out = URL(fileURLWithPath: CommandLine.arguments[1])
let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
precondition(CGImageDestinationFinalize(dest), "could not write \(out.path)")
print("wrote \(out.path)")
