import AppKit
import SwiftUI
import CoreGraphics

/// Renders the Ploma-family geometric "A" + 4-point violet sparkle logo for Aera:
/// - Menu bar: crisp geometric "A", with the Ploma violet 4-point star lighting up whenever a finger touches the trackpad
/// - Panel & App icon: deep obsidian (#07090D) + violet radial glow (#B448FA / #7C5CFF) + pure white (#F8F8FA) "A" + violet sparkle star
enum AeraIcon {
    // Shared 64x64 design grid (matching Ploma Studio's exact proportions & colors)
    private static func mapPoint(_ x: CGFloat, _ y: CGFloat, in rect: CGRect) -> CGPoint {
        let sx = rect.width / 64.0
        let sy = rect.height / 64.0
        // Convert SVG y-down (0..64) into CoreGraphics y-up
        return CGPoint(x: rect.minX + x * sx, y: rect.minY + (64.0 - y) * sy)
    }

    /// Geometric Bauhaus "A" path matching Ploma Studio's 5.2-unit stroke weight & visual footprint.
    static func makeAPath(in rect: CGRect) -> CGPath {
        let p = CGMutablePath()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { mapPoint(x, y, in: rect) }

        // Outer silhouette (flat geometric apex & feet, 5.2-unit stroke thickness)
        p.move(to: pt(24.2, 21.0))
        p.addLine(to: pt(29.8, 21.0))
        p.addLine(to: pt(41.2, 52.0))
        p.addLine(to: pt(35.5, 52.0))
        p.addLine(to: pt(32.6, 44.0))
        p.addLine(to: pt(21.4, 44.0))
        p.addLine(to: pt(18.5, 52.0))
        p.addLine(to: pt(12.8, 52.0))
        p.closeSubpath()

        // Inner triangular cutout
        p.move(to: pt(27.0, 27.6))
        p.addLine(to: pt(23.0, 39.2))
        p.addLine(to: pt(31.0, 39.2))
        p.closeSubpath()

        return p
    }

    /// Exact Ploma Studio 4-point sparkle star path centered at (48, 18.5) in 64x64 grid.
    static func makeStarPath(in rect: CGRect) -> CGPath {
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

    /// Draws the Ploma Studio 4-point star filled with the signature #8B6EFF -> #B448FA -> #DC9BFF gradient.
    private static func drawVioletStar(in ctx: CGContext, rect: CGRect, cs: CGColorSpace) {
        let starPath = makeStarPath(in: rect)
        ctx.saveGState()
        ctx.addPath(starPath)
        ctx.clip()

        let starColors = [
            CGColor(colorSpace: cs, components: [0.545, 0.431, 1.000, 1.0])!, // #8B6EFF
            CGColor(colorSpace: cs, components: [0.706, 0.282, 0.980, 1.0])!, // #B448FA
            CGColor(colorSpace: cs, components: [0.863, 0.608, 1.000, 1.0])!  // #DC9BFF
        ] as CFArray
        let starGrad = CGGradient(colorsSpace: cs, colors: starColors, locations: [0.0, 0.52, 1.0])!
        ctx.drawLinearGradient(
            starGrad,
            start: mapPoint(40.5, 11.0, in: rect),
            end: mapPoint(55.5, 26.0, in: rect),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        ctx.restoreGState()
    }

    /// Menu bar icon: crisp geometric "A" (adapts to light/dark menu bar), plus the Ploma violet
    /// 4-point sparkle star lighting up whenever a finger touches the trackpad!
    static func menuBarImage(isTouching: Bool, isDragging: Bool, isWarning: Bool) -> NSImage {
        let size = NSSize(width: 20, height: 18)
        let showStar = isTouching || isDragging
        let img = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            // Map our 64x64 grid cleanly inside the 20x18 menu bar box so both "A" and the
            // upper-right star sit crisply without clipping.
            let gridRect = CGRect(x: -1.8, y: -2.6, width: 24.0, height: 24.0)

            // Draw crisp "A" using system menu bar foreground color
            let aPath = makeAPath(in: gridRect)
            ctx.saveGState()
            ctx.addPath(aPath)
            ctx.setFillColor(NSColor.labelColor.cgColor)
            ctx.fillPath(using: .evenOdd)
            ctx.restoreGState()

            if showStar {
                // Slightly larger sparkle in menu bar for crisp Retina visibility
                let starGrid = CGRect(x: -2.4, y: -3.0, width: 25.2, height: 25.2)
                drawVioletStar(in: ctx, rect: starGrid, cs: cs)
            } else if isWarning {
                let dotRect = CGRect(x: rect.maxX - 5.2, y: 1.5, width: 4.2, height: 4.2)
                ctx.addEllipse(in: dotRect)
                ctx.setFillColor(NSColor.systemOrange.cgColor)
                ctx.fillPath()
            }
            return true
        }
        // Monochrome template when idle so macOS renders native menu bar contrast;
        // non-template when the violet star (or orange warning dot) is active so colors shine!
        img.isTemplate = (!showStar && !isWarning)
        return img
    }

    /// Full-color Ploma-style Aera squircle icon (#07090D + violet radial glow + #F8F8FA "A" + violet star).
    static func fullColorNSImage(size: CGFloat) -> NSImage {
        let nsSize = NSSize(width: size, height: size)
        return NSImage(size: nsSize, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let tileRect = rect.insetBy(dx: 0.5, dy: 0.5)
            let r = tileRect.width * 0.25
            let bgPath = CGPath(roundedRect: tileRect, cornerWidth: r, cornerHeight: r, transform: nil)

            ctx.saveGState()
            ctx.addPath(bgPath)
            ctx.clip()

            // Solid obsidian base (#07090D)
            ctx.setFillColor(CGColor(colorSpace: cs, components: [0.0275, 0.0353, 0.0510, 1.0])!)
            ctx.fill(tileRect)

            // Ploma radial violet ambient glow behind the star (cx=72%, cy=22% from top, r=72%)
            let glowCenter = CGPoint(
                x: tileRect.minX + tileRect.width * 0.72,
                y: tileRect.minY + tileRect.height * 0.78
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
                endRadius: tileRect.width * 0.72,
                options: [.drawsAfterEndLocation]
            )

            // Crisp off-white geometric "A" (#F8F8FA)
            let aPath = makeAPath(in: tileRect)
            ctx.addPath(aPath)
            ctx.setFillColor(CGColor(colorSpace: cs, components: [0.973, 0.973, 0.980, 1.0])!)
            ctx.fillPath(using: .evenOdd)

            // Ploma violet 4-point sparkle star
            drawVioletStar(in: ctx, rect: tileRect, cs: cs)

            // Subtle white rim border (rgba(255,255,255,0.14))
            ctx.addPath(bgPath)
            ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.14])!)
            ctx.setLineWidth(max(1.0, tileRect.width * (1.5 / 64.0)))
            ctx.strokePath()

            ctx.restoreGState()
            return true
        }
    }
}

/// SwiftUI wrapper displaying the crisp full-color Ploma-style Aera app icon.
struct AeraIconView: View {
    let size: CGFloat

    var body: some View {
        Image(nsImage: AeraIcon.fullColorNSImage(size: size))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}
