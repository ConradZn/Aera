import Foundation
import AppKit
import CoreGraphics

let rootDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let assetsDir = rootDir.appendingPathComponent("assets")
let iconsetDir = assetsDir.appendingPathComponent("AppIcon.iconset")
let docsDir = rootDir.appendingPathComponent("docs")

try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: docsDir, withIntermediateDirectories: true)

func mapPoint(_ x: CGFloat, _ y: CGFloat, in rect: CGRect) -> CGPoint {
    let sx = rect.width / 64.0
    let sy = rect.height / 64.0
    return CGPoint(x: rect.minX + x * sx, y: rect.minY + (64.0 - y) * sy)
}

func makeAPath(in rect: CGRect) -> CGPath {
    let p = CGMutablePath()
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { mapPoint(x, y, in: rect) }

    p.move(to: pt(24.2, 21.0))
    p.addLine(to: pt(29.8, 21.0))
    p.addLine(to: pt(41.2, 52.0))
    p.addLine(to: pt(35.5, 52.0))
    p.addLine(to: pt(32.6, 44.0))
    p.addLine(to: pt(21.4, 44.0))
    p.addLine(to: pt(18.5, 52.0))
    p.addLine(to: pt(12.8, 52.0))
    p.closeSubpath()

    p.move(to: pt(27.0, 27.6))
    p.addLine(to: pt(23.0, 39.2))
    p.addLine(to: pt(31.0, 39.2))
    p.closeSubpath()

    return p
}

func makeStarPath(in rect: CGRect) -> CGPath {
    let p = CGMutablePath()
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { mapPoint(x, y, in: rect) }

    p.move(to: pt(48.0, 11.0))
    p.addCurve(to: pt(55.5, 18.5), control1: pt(48.0, 16.5), control2: pt(50.0, 18.5))
    p.addCurve(to: pt(48.0, 26.0), control1: pt(50.0, 18.5), control2: pt(48.0, 20.5))
    p.addCurve(to: pt(40.5, 18.5), control1: pt(48.0, 20.5), control2: pt(46.0, 18.5))
    p.addCurve(to: pt(48.0, 11.0), control1: pt(46.0, 18.5), control2: pt(48.0, 16.5))
    p.closeSubpath()

    return p
}

/// Renders the Ploma-family macOS app icon (obsidian #07090D + violet radial glow + #F8F8FA "A" + violet sparkle star).
func renderIcon(pixelSize: Int) -> Data {
    let size = CGFloat(pixelSize)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: cs,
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
        color: CGColor(colorSpace: cs, components: [0, 0, 0, 0.48])!
    )
    ctx.addPath(squirclePath)
    ctx.setFillColor(CGColor(colorSpace: cs, components: [0.0275, 0.0353, 0.0510, 1.0])!)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle for obsidian base + violet ambient glow + white A + violet star
    ctx.saveGState()
    ctx.addPath(squirclePath)
    ctx.clip()

    // Solid obsidian base (#07090D)
    ctx.setFillColor(CGColor(colorSpace: cs, components: [0.0275, 0.0353, 0.0510, 1.0])!)
    ctx.fill(rect)

    // Ploma radial violet ambient glow (cx=72%, cy=22% from top, r=72%)
    let glowCenter = CGPoint(
        x: rect.minX + rect.width * 0.72,
        y: rect.minY + rect.height * 0.78
    )
    let glowColors = [
        CGColor(colorSpace: cs, components: [0.706, 0.282, 0.980, 0.34])!, // #B448FA @ 34%
        CGColor(colorSpace: cs, components: [0.486, 0.361, 1.000, 0.16])!, // #7C5CFF @ 16%
        CGColor(colorSpace: cs, components: [0.0275, 0.0353, 0.0510, 0.0])!
    ] as CFArray
    let glowGrad = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0.0, 0.50, 1.0])!
    ctx.drawRadialGradient(
        glowGrad,
        startCenter: glowCenter,
        startRadius: 0,
        endCenter: glowCenter,
        endRadius: rect.width * 0.72,
        options: [.drawsAfterEndLocation]
    )

    // Subtle glass rim inside squircle (rgba(255,255,255,0.14))
    let strokeW = max(1.0, rect.width * (1.5 / 64.0))
    let borderRect = rect.insetBy(dx: strokeW * 0.5, dy: strokeW * 0.5)
    let borderPath = CGPath(
        roundedRect: borderRect,
        cornerWidth: max(1.0, cornerRadius - strokeW * 0.5),
        cornerHeight: max(1.0, cornerRadius - strokeW * 0.5),
        transform: nil
    )
    ctx.addPath(borderPath)
    ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.14])!)
    ctx.setLineWidth(strokeW)
    ctx.strokePath()

    // Crisp off-white geometric "A" (#F8F8FA)
    let aPath = makeAPath(in: rect)
    ctx.addPath(aPath)
    ctx.setFillColor(CGColor(colorSpace: cs, components: [0.973, 0.973, 0.980, 1.0])!)
    ctx.fillPath(using: .evenOdd)

    // Ploma 4-point violet sparkle star (#8B6EFF -> #B448FA -> #DC9BFF)
    let starPath = makeStarPath(in: rect)
    ctx.saveGState()
    ctx.addPath(starPath)
    ctx.clip()

    let starColors = [
        CGColor(colorSpace: cs, components: [0.545, 0.431, 1.000, 1.0])!,
        CGColor(colorSpace: cs, components: [0.706, 0.282, 0.980, 1.0])!,
        CGColor(colorSpace: cs, components: [0.863, 0.608, 1.000, 1.0])!
    ] as CFArray
    let starGrad = CGGradient(colorsSpace: cs, colors: starColors, locations: [0.0, 0.52, 1.0])!
    ctx.drawLinearGradient(
        starGrad,
        start: mapPoint(40.5, 11.0, in: rect),
        end: mapPoint(55.5, 26.0, in: rect),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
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

// Export exact matching Ploma-style SVG for website navbar & favicon
let svgContent = """
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none">
  <defs>
    <radialGradient id="g" cx="72%" cy="22%" r="72%">
      <stop offset="0%" stop-color="#B448FA" stop-opacity="0.34" />
      <stop offset="50%" stop-color="#7C5CFF" stop-opacity="0.16" />
      <stop offset="100%" stop-color="#07090D" stop-opacity="0" />
    </radialGradient>
    <linearGradient id="starGrad" x1="40.5" y1="11" x2="55.5" y2="26" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#8B6EFF" />
      <stop offset="52%" stop-color="#B448FA" />
      <stop offset="100%" stop-color="#DC9BFF" />
    </linearGradient>
  </defs>
  <rect width="64" height="64" rx="16" fill="#07090D" />
  <rect width="64" height="64" rx="16" fill="url(#g)" />
  <rect x="0.75" y="0.75" width="62.5" height="62.5" rx="15.25" stroke="rgba(255,255,255,0.14)" stroke-width="1.5" />
  <path fill-rule="evenodd" d="M 24.2 21 L 29.8 21 L 41.2 52 L 35.5 52 L 32.6 44 L 21.4 44 L 18.5 52 L 12.8 52 Z M 27 27.6 L 23 39.2 L 31 39.2 Z" fill="#F8F8FA" />
  <path d="M 48 11 C 48 16.5, 50 18.5, 55.5 18.5 C 50 18.5, 48 20.5, 48 26 C 48 20.5, 46 18.5, 40.5 18.5 C 46 18.5, 48 16.5, 48 11 Z" fill="url(#starGrad)" />
</svg>
"""
try svgContent.write(to: docsDir.appendingPathComponent("favicon.svg"), atomically: true, encoding: .utf8)

print("Generated Ploma-style Aera iconset, icon-1024.png, apple-touch-icon.png, and favicon.svg!")
