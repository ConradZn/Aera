import Foundation
import AppKit
import CoreGraphics

let rootDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let assetsDir = rootDir.appendingPathComponent("assets")
let iconsetDir = assetsDir.appendingPathComponent("AppIcon.iconset")
let docsDir = rootDir.appendingPathComponent("docs")

try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: docsDir, withIntermediateDirectories: true)

/// Builds a mathematically symmetric, custom sculpted geometric-kinetic "A" glyph for Aera
/// in SVG-style y-down 1024x1024 coordinates, then flips to CoreGraphics y-up.
func makeCustomAPath(canvasSize: CGFloat) -> CGPath {
    let scale = canvasSize / 1024.0
    let p = CGMutablePath()

    // Helper: y-down 1024 coordinate -> CG y-up scaled coordinate, with subtle -4.5 deg kinetic slant
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        let cx: CGFloat = 512.0
        let cy: CGFloat = 512.0
        let dx = x - cx
        let dy = y - cy
        let slant: CGFloat = -0.0787 // tan(4.5 deg)
        let sx = cx + dx - dy * slant
        let sy = cy + dy
        return CGPoint(x: sx * scale, y: (1024.0 - sy) * scale)
    }

    // Outer silhouette (clockwise in y-down)
    p.move(to: pt(464, 266))
    p.addCurve(to: pt(560, 266), control1: pt(478, 238), control2: pt(546, 238))
    p.addLine(to: pt(774, 756))
    p.addQuadCurve(to: pt(760, 774), control: pt(780, 774))
    p.addLine(to: pt(682, 774))
    p.addQuadCurve(to: pt(666, 760), control: pt(670, 774))
    p.addLine(to: pt(624, 668))
    // Subtle aerodynamic upward arch on crossbar underside
    p.addCurve(to: pt(400, 668), control1: pt(568, 648), control2: pt(456, 648))
    p.addLine(to: pt(358, 760))
    p.addQuadCurve(to: pt(342, 774), control: pt(354, 774))
    p.addLine(to: pt(264, 774))
    p.addQuadCurve(to: pt(250, 756), control: pt(244, 774))
    p.closeSubpath()

    // Inner triangular counter (counter-clockwise in y-down -> crisp cutout in both nonzero & even-odd)
    p.move(to: pt(512, 404))
    p.addLine(to: pt(435, 586))
    p.addQuadCurve(to: pt(589, 586), control: pt(512, 574))
    p.closeSubpath()

    return p
}

/// Renders the full macOS app icon at the specified pixel size.
func renderIcon(pixelSize: Int) -> Data {
    let size = CGFloat(pixelSize)
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    // macOS HIG icon grid: 824x824 squircle centered in 1024x1024 canvas
    let pad = size * (100.0 / 1024.0)
    let rect = CGRect(x: pad, y: pad, width: size - 2 * pad, height: size - 2 * pad)
    let cornerRadius = rect.width * 0.2237
    let squirclePath = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle macOS drop shadow under the icon tile
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.018),
        blur: size * 0.036,
        color: CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.42])!
    )
    ctx.addPath(squirclePath)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.11, 0.11, 0.125, 1.0])!)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle for dark charcoal background + ambient glow
    ctx.saveGState()
    ctx.addPath(squirclePath)
    ctx.clip()

    // Dark charcoal vertical gradient (#29292f -> #18181c)
    let bgColors = [
        CGColor(colorSpace: colorSpace, components: [0.165, 0.165, 0.185, 1.0])!,
        CGColor(colorSpace: colorSpace, components: [0.120, 0.120, 0.135, 1.0])!,
        CGColor(colorSpace: colorSpace, components: [0.092, 0.092, 0.105, 1.0])!
    ] as CFArray
    let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.55, 1.0])!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: size * 0.5, y: rect.maxY),
        end: CGPoint(x: size * 0.5, y: rect.minY),
        options: []
    )

    // Very soft radial ambient glow behind the "A"
    let glowColors = [
        CGColor(colorSpace: colorSpace, components: [1.0, 0.24, 0.48, 0.13])!,
        CGColor(colorSpace: colorSpace, components: [0.38, 0.30, 0.92, 0.06])!,
        CGColor(colorSpace: colorSpace, components: [0.0, 0.0, 0.0, 0.0])!
    ] as CFArray
    let glowGrad = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 0.45, 1.0])!
    ctx.drawRadialGradient(
        glowGrad,
        startCenter: CGPoint(x: size * 0.50, y: size * 0.50),
        startRadius: 0,
        endCenter: CGPoint(x: size * 0.50, y: size * 0.50),
        endRadius: rect.width * 0.48,
        options: []
    )

    // Subtle glass top highlight rim inside squircle
    let borderRect = rect.insetBy(dx: size * 0.005, dy: size * 0.005)
    let borderPath = CGPath(
        roundedRect: borderRect,
        cornerWidth: cornerRadius - size * 0.005,
        cornerHeight: cornerRadius - size * 0.005,
        transform: nil
    )
    ctx.addPath(borderPath)
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.11])!)
    ctx.setLineWidth(max(1.0, size * 0.010))
    ctx.strokePath()

    // Draw custom "A" with subtle shadow
    let aPath = makeCustomAPath(canvasSize: size)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.015),
        blur: size * 0.045,
        color: CGColor(colorSpace: colorSpace, components: [0.0, 0.0, 0.0, 0.55])!
    )
    ctx.addPath(aPath)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.1, 0.1, 0.1, 1.0])!)
    ctx.fillPath(using: .evenOdd)
    ctx.restoreGState()

    // Fill custom "A" with Aera signature gradient (#ff881a -> #ff3377 -> #634cf0)
    ctx.saveGState()
    ctx.addPath(aPath)
    ctx.clip(using: .evenOdd)

    let textColors = [
        CGColor(colorSpace: colorSpace, components: [1.000, 0.533, 0.102, 1.0])!, // #ff881a
        CGColor(colorSpace: colorSpace, components: [1.000, 0.200, 0.467, 1.0])!, // #ff3377
        CGColor(colorSpace: colorSpace, components: [0.388, 0.298, 0.941, 1.0])!  // #634cf0
    ] as CFArray
    let textGrad = CGGradient(colorsSpace: colorSpace, colors: textColors, locations: [0.0, 0.50, 1.0])!
    ctx.drawLinearGradient(
        textGrad,
        start: CGPoint(x: size * 0.26, y: size * 0.76),
        end: CGPoint(x: size * 0.76, y: size * 0.24),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    ctx.restoreGState()

    // Tiny specular edge sheen on the A for extra polish
    ctx.saveGState()
    ctx.addPath(aPath)
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.14])!)
    ctx.setLineWidth(max(0.5, size * 0.004))
    ctx.strokePath()
    ctx.restoreGState()

    ctx.restoreGState()

    let cgImage = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: cgImage)
    return rep.representation(using: .png, properties: [:])!
}

// Generate all required macOS iconset PNGs
let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in sizes {
    let data = renderIcon(pixelSize: px)
    try data.write(to: iconsetDir.appendingPathComponent(name))
    if px == 1024 {
        try data.write(to: assetsDir.appendingPathComponent("icon-1024.png"))
    }
    if name == "icon_128x128@2x.png" {
        try data.write(to: docsDir.appendingPathComponent("apple-touch-icon.png"))
    }
}

// Export exact matching SVG for website navbar & favicon
let svgContent = """
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">
  <defs>
    <linearGradient id="bg" x1="50%" y1="0%" x2="50%" y2="100%">
      <stop offset="0%" stop-color="#2a2a2f"/>
      <stop offset="55%" stop-color="#1f1f23"/>
      <stop offset="100%" stop-color="#17171b"/>
    </linearGradient>
    <radialGradient id="glow" cx="50%" cy="50%" r="48%">
      <stop offset="0%" stop-color="#ff3d7a" stop-opacity="0.16"/>
      <stop offset="48%" stop-color="#614ce8" stop-opacity="0.07"/>
      <stop offset="100%" stop-color="#000000" stop-opacity="0"/>
    </radialGradient>
    <linearGradient id="aeraGrad" x1="18%" y1="18%" x2="82%" y2="82%">
      <stop offset="0%" stop-color="#ff881a"/>
      <stop offset="50%" stop-color="#ff3377"/>
      <stop offset="100%" stop-color="#634cf0"/>
    </linearGradient>
    <filter id="aShadow" x="-15%" y="-15%" width="130%" height="130%">
      <feDropShadow dx="0" dy="14" stdDeviation="20" flood-color="#000000" flood-opacity="0.45"/>
    </filter>
  </defs>
  <rect x="64" y="64" width="896" height="896" rx="200" fill="url(#bg)" stroke="rgba(255,255,255,0.12)" stroke-width="10"/>
  <rect x="64" y="64" width="896" height="896" rx="200" fill="url(#glow)"/>
  <g transform="translate(512 512) skewX(-4.5) translate(-512 -512)" filter="url(#aShadow)">
    <path fill-rule="evenodd" d="M 464 266 C 478 238 546 238 560 266 L 774 756 Q 780 774 760 774 L 682 774 Q 670 774 666 760 L 624 668 C 568 648 456 648 400 668 L 358 760 Q 354 774 342 774 L 264 774 Q 244 774 250 756 Z M 512 404 L 435 586 Q 512 574 589 586 Z" fill="url(#aeraGrad)" stroke="rgba(255,255,255,0.14)" stroke-width="4"/>
  </g>
</svg>
"""
try svgContent.write(to: docsDir.appendingPathComponent("favicon.svg"), atomically: true, encoding: .utf8)

print("Generated Aera iconset, icon-1024.png, apple-touch-icon.png, and favicon.svg!")
