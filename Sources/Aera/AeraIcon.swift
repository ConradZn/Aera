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
                    color: CGColor(colorSpace: cs, components: [0.02, 0.01, 0.06, 0.55])!
                )
                ctx.addPath(bgPath)
                ctx.setFillColor(CGColor(colorSpace: cs, components: [0.047, 0.043, 0.075, 1.0])!)
                ctx.fillPath()
                ctx.restoreGState()
            }

            ctx.saveGState()
            ctx.addPath(bgPath)
            ctx.clip()

            // Deep midnight obsidian-violet background matching PrismUI dark identity (#08070C -> #0D0C14 -> #12101E)
            let bgColors = [
                CGColor(colorSpace: cs, components: [0.075, 0.063, 0.125, 1.0])!, // #131020 top-right subtle lift
                CGColor(colorSpace: cs, components: [0.051, 0.047, 0.078, 1.0])!, // #0D0C14 mid
                CGColor(colorSpace: cs, components: [0.031, 0.027, 0.047, 1.0])!  // #08070C bottom-left deep obsidian
            ] as CFArray
            let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 0.50, 1.0])!
            ctx.drawLinearGradient(
                bgGrad,
                start: CGPoint(x: tileRect.maxX, y: tileRect.maxY),
                end: CGPoint(x: tileRect.minX, y: tileRect.minY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )

            // Delicate ambient periwinkle-violet mist behind the letter
            let mistCenter = mapPoint(36.0, 26.0, in: tileRect)
            let mistColors = [
                CGColor(colorSpace: cs, components: [0.616, 0.561, 1.000, 0.13])!, // #9D8FFF soft mist
                CGColor(colorSpace: cs, components: [0.520, 0.450, 0.960, 0.04])!,
                CGColor(colorSpace: cs, components: [0.051, 0.047, 0.078, 0.00])!
            ] as CFArray
            let mist = CGGradient(colorsSpace: cs, colors: mistColors, locations: [0.0, 0.52, 1.0])!
            ctx.drawRadialGradient(
                mist,
                startCenter: mistCenter,
                startRadius: 0,
                endCenter: mistCenter,
                endRadius: tileRect.width * 0.62,
                options: [.drawsAfterEndLocation]
            )

            // Centered sculpted "A" filled with soft periwinkle-lavender gradient (#ECE7FF -> #C6BFFA -> #8D7FF7) + crisp star cutout
            ctx.saveGState()
            ctx.setShadow(
                offset: CGSize(width: 0, height: -tileRect.height * 0.014),
                blur: tileRect.width * 0.055,
                color: CGColor(colorSpace: cs, components: [0.553, 0.498, 0.969, 0.30])!
            )
            ctx.beginTransparencyLayer(in: tileRect, auxiliaryInfo: nil)
            ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 1.0])!)
            strokeSculptedA(in: ctx, rect: tileRect)
            // Carve clean star-shaped notch right out of the A's upper-right stroke
            ctx.setBlendMode(.clear)
            ctx.addPath(makeStarPath(cx: 42.0, cy: 24.5, r: 10.6, in: tileRect))
            ctx.fillPath()
            // Fill the sculpted A silhouette with the soft lavender-to-periwinkle gradient
            ctx.setBlendMode(.sourceIn)
            let letterCols = [
                CGColor(colorSpace: cs, components: [0.925, 0.906, 1.000, 1.0])!, // #ECE7FF left
                CGColor(colorSpace: cs, components: [0.788, 0.757, 0.980, 1.0])!, // #C9C1FA mid
                CGColor(colorSpace: cs, components: [0.569, 0.514, 0.980, 1.0])!  // #9183FA right
            ] as CFArray
            let letterGrad = CGGradient(colorsSpace: cs, colors: letterCols, locations: [0.0, 0.52, 1.0])!
            ctx.drawLinearGradient(
                letterGrad,
                start: mapPoint(15, 22, in: tileRect),
                end: mapPoint(49, 44, in: tileRect),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
            ctx.endTransparencyLayer()
            ctx.restoreGState()

            // Crisp luminous lavender-periwinkle star nestled inside the cutout
            let starPath = makeStarPath(cx: 42.0, cy: 24.5, r: 8.2, in: tileRect)
            ctx.saveGState()
            ctx.setShadow(
                offset: .zero,
                blur: tileRect.width * 0.055,
                color: CGColor(colorSpace: cs, components: [0.616, 0.561, 1.000, 0.55])!
            )
            ctx.addPath(starPath)
            ctx.clip()
            let starCols = [
                CGColor(colorSpace: cs, components: [0.945, 0.929, 1.000, 1.0])!, // #F1EDFF
                CGColor(colorSpace: cs, components: [0.635, 0.576, 1.000, 1.0])!  // #A293FF
            ] as CFArray
            let starGrad = CGGradient(colorsSpace: cs, colors: starCols, locations: [0.0, 1.0])!
            ctx.drawLinearGradient(
                starGrad,
                start: mapPoint(34, 16, in: tileRect),
                end: mapPoint(50, 33, in: tileRect),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
            ctx.restoreGState()

            // Subtle Tahoe glass edge rim
            ctx.addPath(bgPath)
            ctx.setStrokeColor(CGColor(colorSpace: cs, components: [0.85, 0.82, 1.00, 0.16])!)
            ctx.setLineWidth(max(1.0, tileRect.width * (1.5 / 64.0)))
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
