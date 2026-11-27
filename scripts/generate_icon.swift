import Foundation
import AppKit
import CoreGraphics

let rootDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assetsDir = rootDir.appendingPathComponent("assets")
let iconsetDir = assetsDir.appendingPathComponent("AppIcon.iconset")
let docsDir = rootDir.appendingPathComponent("docs")

try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: docsDir, withIntermediateDirectories: true)

/// Builds a mathematically symmetric, custom sculpted geometric-kinetic "S" glyph
/// in SVG-style y-down 1024x1024 coordinates, then flips to CoreGraphics y-up.
func makeCustomSPath(canvasSize: CGFloat) -> CGPath {
    let scale = canvasSize / 1024.0
    let p = CGMutablePath()

    // Helper: y-down 1024 coordinate -> CG y-up scaled coordinate, with subtle -6 deg kinetic slant
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        let cx: CGFloat = 512.0
        let cy: CGFloat = 512.0
        let dx = x - cx
        let dy = y - cy
        // Subtle forward italic slant (-6.5 deg) for bespoke "Snap" feel
        let slant: CGFloat = -0.115
        let sx = cx + dx - dy * slant
        let sy = cy + dy
        return CGPoint(x: sx * scale, y: (1024.0 - sy) * scale)
    }

    // 180-degree rotational mirror helper around (512, 512)
    func m(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        pt(1024.0 - x, 1024.0 - y)
    }

    // Start at top-right beveled terminal outer tip
    p.move(to: pt(698, 304))

    // Crisp architectural bevel cut on upper-right terminal
    p.addLine(to: pt(604, 372))

    // Upper inner arch (right -> top -> left inner pocket)
    p.addCurve(
        to: pt(516, 336),
        control1: pt(584, 344),
        control2: pt(554, 336)
    )
    p.addCurve(
        to: pt(422, 390),
        control1: pt(462, 336),
        control2: pt(422, 356)
    )
    // Left inner pocket turning smoothly into diagonal spine
    p.addCurve(
        to: pt(532, 464),
        control1: pt(422, 428),
        control2: pt(462, 444)
    )
    // Upper-side of diagonal waist sweeping into right outer belly
    p.addCurve(
        to: pt(716, 616),
        control1: pt(636, 492),
        control2: pt(716, 534)
    )
    // Lower-right outer curve down to bottom outer apex
    p.addCurve(
        to: pt(512, 774),
        control1: pt(716, 718),
        control2: pt(634, 774)
    )
    // Bottom outer apex sweeping up to bottom-left beveled terminal outer tip
    p.addCurve(
        to: m(698, 304),
        control1: pt(424, 774),
        control2: pt(358, 750)
    )

    // Crisp architectural bevel cut on lower-left terminal (exact 180° mirror!)
    p.addLine(to: m(604, 372))

    // Lower inner arch (exact 180° mirror!)
    p.addCurve(
        to: m(516, 336),
        control1: m(584, 344),
        control2: m(554, 336)
    )
    p.addCurve(
        to: m(422, 390),
        control1: m(462, 336),
        control2: m(422, 356)
    )
    // Right inner pocket turning smoothly into lower-side of diagonal spine
    p.addCurve(
        to: m(532, 464),
        control1: m(422, 428),
        control2: m(462, 444)
    )
    // Lower-side of diagonal waist sweeping into left outer belly
    p.addCurve(
        to: m(716, 616),
        control1: m(636, 492),
        control2: m(716, 534)
    )
    // Upper-left outer curve up to top outer apex
    p.addCurve(
        to: m(512, 774),
        control1: m(716, 718),
        control2: m(634, 774)
    )
    // Top outer apex sweeping back to top-right beveled terminal outer tip
    p.addCurve(
        to: pt(698, 304),
        control1: m(424, 774),
        control2: m(358, 750)
    )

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

    // Clip to squircle for dark charcoal (slightly greyish black) background + ambient glow
    ctx.saveGState()
    ctx.addPath(squirclePath)
    ctx.clip()

    // Dark charcoal / slightly greyish black vertical gradient (#29292f -> #18181c)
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

    // Very soft radial ambient glow behind the "S" matching the "Tak akorát." gradient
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

    // Draw custom "S" with subtle shadow
    let sPath = makeCustomSPath(canvasSize: size)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.015),
        blur: size * 0.045,
        color: CGColor(colorSpace: colorSpace, components: [0.0, 0.0, 0.0, 0.55])!
    )
    ctx.addPath(sPath)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.1, 0.1, 0.1, 1.0])!)
    ctx.fillPath()
    ctx.restoreGState()

    // Fill custom "S" with exact "Tak akorát." gradient (#ff881a -> #ff3377 -> #634cf0)
    ctx.saveGState()
    ctx.addPath(sPath)
    ctx.clip()

    let textColors = [
        CGColor(colorSpace: colorSpace, components: [1.000, 0.533, 0.102, 1.0])!, // #ff881a (orange)
        CGColor(colorSpace: colorSpace, components: [1.000, 0.200, 0.467, 1.0])!, // #ff3377 (magenta-pink)
        CGColor(colorSpace: colorSpace, components: [0.388, 0.298, 0.941, 1.0])!  // #634cf0 (violet-indigo)
    ] as CFArray
    let textGrad = CGGradient(colorsSpace: colorSpace, colors: textColors, locations: [0.0, 0.50, 1.0])!
    ctx.drawLinearGradient(
        textGrad,
        start: CGPoint(x: size * 0.28, y: size * 0.74),
        end: CGPoint(x: size * 0.74, y: size * 0.26),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    ctx.restoreGState()

    // Tiny specular edge sheen on the S for extra polish
    ctx.saveGState()
    ctx.addPath(sPath)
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

// Also export exact matching SVG for website navbar & favicon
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
    <linearGradient id="takAkorat" x1="18%" y1="18%" x2="82%" y2="82%">
      <stop offset="0%" stop-color="#ff881a"/>
      <stop offset="50%" stop-color="#ff3377"/>
      <stop offset="100%" stop-color="#634cf0"/>
    </linearGradient>
    <filter id="sShadow" x="-15%" y="-15%" width="130%" height="130%">
      <feDropShadow dx="0" dy="14" stdDeviation="20" flood-color="#000000" flood-opacity="0.45"/>
    </filter>
  </defs>
  <rect x="64" y="64" width="896" height="896" rx="200" fill="url(#bg)" stroke="rgba(255,255,255,0.12)" stroke-width="10"/>
  <rect x="64" y="64" width="896" height="896" rx="200" fill="url(#glow)"/>
  <g transform="translate(512 512) skewX(-6.5) translate(-512 -512)" filter="url(#sShadow)">
    <path d="M 698 304 L 604 372 C 584 344 554 336 516 336 C 462 336 422 356 422 390 C 422 428 462 444 532 464 C 636 492 716 534 716 616 C 716 718 634 774 512 774 C 424 774 358 750 326 720 L 420 652 C 440 680 470 688 508 688 C 562 688 602 668 602 634 C 602 596 562 580 492 560 C 388 532 308 490 308 408 C 308 306 390 250 512 250 C 600 250 666 274 698 304 Z" fill="url(#takAkorat)" stroke="rgba(255,255,255,0.14)" stroke-width="4"/>
  </g>
</svg>
"""
try svgContent.write(to: docsDir.appendingPathComponent("favicon.svg"), atomically: true, encoding: .utf8)

print("Generated iconset, icon-1024.png, apple-touch-icon.png, and favicon.svg!")
