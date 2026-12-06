import AppKit
import SwiftUI
import CoreGraphics

/// Renders the custom Tahoe Liquid Glass purple "A" + cutout star logo for Aera:
/// - Menu bar: centered sculpted "A" with violet 4-point star lighting up on trackpad touch
/// - App & Panel icon: vibrant Tahoe purple liquid-glass squircle + centered sculpted "A" with star cutout
enum AeraIcon {
    private static func mapPoint(_ x: CGFloat, _ y: CGFloat, in rect: CGRect) -> CGPoint {
        let sx = rect.width / 64.0
        let sy = rect.height / 64.0
        return CGPoint(x: rect.minX + x * sx, y: rect.minY + (64.0 - y) * sy)
    }

    /// Draws the centered sculpted modern "A" (arch + floating rounded crossbar) via crisp round-cap strokes.
    private static func strokeSculptedA(in ctx: CGContext, rect: CGRect) {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { mapPoint(x, y, in: rect) }
        let sw = rect.width * (6.7 / 64.0)

        ctx.setLineWidth(sw)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        // Main smooth arched A legs (perfectly centered at x = 32.0, bounds x: 16..48, y: 15..49)
        let arch = CGMutablePath()
        arch.move(to: pt(17.2, 48.0))
        arch.addLine(to: pt(29.3, 18.6))
        arch.addQuadCurve(to: pt(34.7, 18.6), control: pt(32.0, 12.2))
        arch.addLine(to: pt(46.8, 48.0))
        ctx.addPath(arch)
        ctx.strokePath()

        // Clean sculpted inner crossbar (slightly arched upward for organic modern polish)
        let bar = CGMutablePath()
        bar.move(to: pt(23.2, 37.8))
        bar.addQuadCurve(to: pt(40.8, 37.8), control: pt(32.0, 35.8))
        ctx.addPath(bar)
        ctx.strokePath()
    }

    static func makeStarPath(cx: CGFloat, cy: CGFloat, r: CGFloat, in rect: CGRect) -> CGPath {
        let p = CGMutablePath()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { mapPoint(x, y, in: rect) }
        let k = r * 0.255

        p.move(to: pt(cx, cy - r))
        p.addCurve(to: pt(cx + r, cy), control1: pt(cx, cy - k), control2: pt(cx + k, cy))
        p.addCurve(to: pt(cx, cy + r), control1: pt(cx + k, cy), control2: pt(cx, cy + k))
        p.addCurve(to: pt(cx - r, cy), control1: pt(cx, cy + k), control2: pt(cx - k, cy))
        p.addCurve(to: pt(cx, cy - r), control1: pt(cx - k, cy), control2: pt(cx, cy - k))
        p.closeSubpath()
        return p
    }

    /// Menu bar icon: centered sculpted "A" + violet star lighting up on touch!
    static func menuBarImage(isTouching: Bool, isDragging: Bool, isWarning: Bool) -> NSImage {
        let size = NSSize(width: 20, height: 18)
        let showStar = isTouching || isDragging
        let img = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let gridRect = CGRect(x: -1.6, y: -2.6, width: 23.2, height: 23.2)

            // Draw A with optional star cutout when touching
            ctx.saveGState()
            ctx.beginTransparencyLayer(in: rect, auxiliaryInfo: nil)
            ctx.setStrokeColor(NSColor.labelColor.cgColor)
            strokeSculptedA(in: ctx, rect: gridRect)
            if showStar {
                ctx.setBlendMode(.clear)
                ctx.addPath(makeStarPath(cx: 43.2, cy: 23.5, r: 10.8, in: gridRect))
                ctx.fillPath()
            }
            ctx.endTransparencyLayer()
            ctx.restoreGState()

            if showStar {
                let starPath = makeStarPath(cx: 43.2, cy: 23.5, r: 8.6, in: gridRect)
                ctx.saveGState()
                ctx.addPath(starPath)
                ctx.clip()
                let cols = [
                    CGColor(colorSpace: cs, components: [0.58, 0.44, 1.0, 1.0])!,
                    CGColor(colorSpace: cs, components: [0.74, 0.34, 0.99, 1.0])!,
                    CGColor(colorSpace: cs, components: [0.91, 0.72, 1.0, 1.0])!
                ] as CFArray
                let grad = CGGradient(colorsSpace: cs, colors: cols, locations: [0.0, 0.5, 1.0])!
                ctx.drawLinearGradient(grad, start: mapPoint(34, 14, in: gridRect), end: mapPoint(52, 33, in: gridRect), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                ctx.restoreGState()
            } else if isWarning {
                let dotRect = CGRect(x: rect.maxX - 5.2, y: 1.5, width: 4.2, height: 4.2)
                ctx.addEllipse(in: dotRect)
                ctx.setFillColor(NSColor.systemOrange.cgColor)
                ctx.fillPath()
            }
            return true
        }
        img.isTemplate = (!showStar && !isWarning)
        return img
    }

    /// Full-color macOS Tahoe Liquid Glass purple squircle icon with centered sculpted "A" + cutout star.
    static func fullColorNSImage(size: CGFloat, padded: Bool = false) -> NSImage {
        let nsSize = NSSize(width: size, height: size)
        return NSImage(size: nsSize, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let inset = padded ? rect.width * 0.0975 : 0.5
            let tileRect = rect.insetBy(dx: inset, dy: inset)
            let cornerR = tileRect.width * 0.225
            let bgPath = CGPath(roundedRect: tileRect, cornerWidth: cornerR, cornerHeight: cornerR, transform: nil)

            if padded {
                ctx.saveGState()
                ctx.setShadow(
                    offset: CGSize(width: 0, height: -rect.width * 0.018),
                    blur: rect.width * 0.036,
                    color: CGColor(colorSpace: cs, components: [0.06, 0.02, 0.14, 0.42])!
                )
                ctx.addPath(bgPath)
                ctx.setFillColor(CGColor(colorSpace: cs, components: [0.35, 0.12, 0.72, 1.0])!)
                ctx.fillPath()
                ctx.restoreGState()
            }

            ctx.saveGState()
            ctx.addPath(bgPath)
            ctx.clip()

            // Rich vibrant Tahoe purple-violet liquid glass gradient
            let bgColors = [
                CGColor(colorSpace: cs, components: [0.655, 0.345, 1.000, 1.0])!, // #A758FF top
                CGColor(colorSpace: cs, components: [0.490, 0.184, 0.945, 1.0])!, // #7D2FF1 mid
                CGColor(colorSpace: cs, components: [0.278, 0.086, 0.620, 1.0])!  // #47169E bottom
            ] as CFArray
            let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 0.48, 1.0])!
            ctx.drawLinearGradient(
                bgGrad,
                start: CGPoint(x: tileRect.midX, y: tileRect.maxY),
                end: CGPoint(x: tileRect.midX, y: tileRect.minY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )

            // Liquid Glass top specular dome light
            let topHighlightCenter = CGPoint(x: tileRect.midX, y: tileRect.maxY + tileRect.height * 0.12)
            let topGlowColors = [
                CGColor(colorSpace: cs, components: [1.0, 0.96, 1.0, 0.34])!,
                CGColor(colorSpace: cs, components: [0.92, 0.78, 1.0, 0.10])!,
                CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.0])!
            ] as CFArray
            let topGlow = CGGradient(colorsSpace: cs, colors: topGlowColors, locations: [0.0, 0.52, 1.0])!
            ctx.drawRadialGradient(
                topGlow,
                startCenter: topHighlightCenter,
                startRadius: 0,
                endCenter: topHighlightCenter,
                endRadius: tileRect.width * 0.78,
                options: [.drawsAfterEndLocation]
            )

            // Soft lilac glow behind the star cutout
            let bloomCenter = mapPoint(42.0, 24.5, in: tileRect)
            let bloomColors = [
                CGColor(colorSpace: cs, components: [0.96, 0.74, 1.0, 0.40])!,
                CGColor(colorSpace: cs, components: [0.75, 0.38, 1.0, 0.0])!
            ] as CFArray
            let bloom = CGGradient(colorsSpace: cs, colors: bloomColors, locations: [0.0, 1.0])!
            ctx.drawRadialGradient(
                bloom,
                startCenter: bloomCenter,
                startRadius: 0,
                endCenter: bloomCenter,
                endRadius: tileRect.width * 0.44,
                options: [.drawsAfterEndLocation]
            )

            // Centered sculpted "A" with crisp knockout cutout for the star on its upper-right shoulder
            ctx.saveGState()
            ctx.setShadow(
                offset: CGSize(width: 0, height: -tileRect.height * 0.022),
                blur: tileRect.width * 0.045,
                color: CGColor(colorSpace: cs, components: [0.16, 0.03, 0.36, 0.48])!
            )
            ctx.beginTransparencyLayer(in: tileRect, auxiliaryInfo: nil)
            ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.98])!)
            strokeSculptedA(in: ctx, rect: tileRect)
            // Carve clean star-shaped notch right out of the A's upper-right stroke
            ctx.setBlendMode(.clear)
            ctx.addPath(makeStarPath(cx: 42.0, cy: 24.5, r: 10.6, in: tileRect))
            ctx.fillPath()
            ctx.endTransparencyLayer()
            ctx.restoreGState()

            // Crisp luminous glass star nestled inside the cutout
            let starPath = makeStarPath(cx: 42.0, cy: 24.5, r: 8.2, in: tileRect)
            ctx.saveGState()
            ctx.setShadow(
                offset: CGSize(width: 0, height: -tileRect.height * 0.015),
                blur: tileRect.width * 0.04,
                color: CGColor(colorSpace: cs, components: [0.22, 0.04, 0.45, 0.38])!
            )
            ctx.addPath(starPath)
            ctx.clip()
            let starCols = [
                CGColor(colorSpace: cs, components: [1.00, 1.00, 1.00, 0.98])!,
                CGColor(colorSpace: cs, components: [0.93, 0.82, 1.00, 0.92])!
            ] as CFArray
            let starGrad = CGGradient(colorsSpace: cs, colors: starCols, locations: [0.0, 1.0])!
            ctx.drawLinearGradient(
                starGrad,
                start: mapPoint(34, 16, in: tileRect),
                end: mapPoint(50, 33, in: tileRect),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
            ctx.restoreGState()

            // Liquid Glass inner edge rim highlight
            ctx.addPath(bgPath)
            ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.28])!)
            ctx.setLineWidth(max(1.0, tileRect.width * (1.8 / 64.0)))
            ctx.strokePath()

            ctx.restoreGState()
            return true
        }
    }
}

struct AeraIconView: View {
    let size: CGFloat

    var body: some View {
        Image(nsImage: AeraIcon.fullColorNSImage(size: size, padded: false))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}
