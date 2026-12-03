import AppKit
import SwiftUI
import CoreGraphics

/// Renders the bespoke sculpted kinetic "A" logo used across Aera:
/// - Monochrome Retina template vector for the macOS menu bar
/// - Full-color dark-charcoal + orange/pink/violet gradient squircle for the panel UI
enum AeraIcon {
    /// Builds the exact custom geometric-kinetic "A" path scaled to `size` in CoreGraphics y-up coordinates.
    static func makeAPath(in size: CGSize, insetRatio: CGFloat = 0.0) -> CGPath {
        let s = min(size.width, size.height)
        let pad = s * insetRatio
        let drawSize = s - 2 * pad
        let scale = drawSize / 1024.0
        let ox = (size.width - drawSize) * 0.5
        let oy = (size.height - drawSize) * 0.5

        let p = CGMutablePath()

        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            let cx: CGFloat = 512.0
            let cy: CGFloat = 512.0
            let dx = x - cx
            let dy = y - cy
            let slant: CGFloat = -0.0787 // -4.5 deg kinetic slant
            let sx = cx + dx - dy * slant
            let sy = cy + dy
            return CGPoint(x: ox + sx * scale, y: oy + (1024.0 - sy) * scale)
        }

        // Outer silhouette
        p.move(to: pt(464, 266))
        p.addCurve(to: pt(560, 266), control1: pt(478, 238), control2: pt(546, 238))
        p.addLine(to: pt(774, 756))
        p.addQuadCurve(to: pt(760, 774), control: pt(780, 774))
        p.addLine(to: pt(682, 774))
        p.addQuadCurve(to: pt(666, 760), control: pt(670, 774))
        p.addLine(to: pt(624, 668))
        p.addCurve(to: pt(400, 668), control1: pt(568, 648), control2: pt(456, 648))
        p.addLine(to: pt(358, 760))
        p.addQuadCurve(to: pt(342, 774), control: pt(354, 774))
        p.addLine(to: pt(264, 774))
        p.addQuadCurve(to: pt(250, 756), control: pt(244, 774))
        p.closeSubpath()

        // Inner triangular counter
        p.move(to: pt(512, 404))
        p.addLine(to: pt(435, 586))
        p.addQuadCurve(to: pt(589, 586), control: pt(512, 574))
        p.closeSubpath()

        return p
    }

    /// Crisp monochrome Retina template image of the custom "A" for the macOS menu bar.
    static func menuBarImage(isDragging: Bool, isWarning: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            // Draw the custom A bold & crisp inside the 18x18 menu bar box
            let aPath = makeAPath(in: CGSize(width: 24, height: 24))
            ctx.saveGState()
            ctx.translateBy(x: -3.0, y: -3.0)
            ctx.addPath(aPath)
            ctx.setFillColor(NSColor.labelColor.cgColor)
            ctx.fillPath(using: .evenOdd)
            ctx.restoreGState()

            if isDragging || isWarning {
                // Small indicator dot in bottom-right corner
                let dotRect = CGRect(x: rect.maxX - 5.2, y: 1.2, width: 4.2, height: 4.2)
                ctx.addEllipse(in: dotRect)
                ctx.setFillColor(NSColor.labelColor.cgColor)
                ctx.fillPath()
            }
            return true
        }
        img.isTemplate = true
        return img
    }

    /// Full-color Aera squircle icon (dark charcoal + orange/magenta/violet gradient A).
    static func fullColorNSImage(size: CGFloat) -> NSImage {
        let nsSize = NSSize(width: size, height: size)
        return NSImage(size: nsSize, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let r = rect.width * 0.24
            let bgPath = CGPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerWidth: r, cornerHeight: r, transform: nil)

            ctx.saveGState()
            ctx.addPath(bgPath)
            ctx.clip()

            let bgColors = [
                CGColor(colorSpace: cs, components: [0.175, 0.175, 0.198, 1.0])!,
                CGColor(colorSpace: cs, components: [0.105, 0.105, 0.120, 1.0])!
            ] as CFArray
            let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 1.0])!
            ctx.drawLinearGradient(
                bgGrad,
                start: CGPoint(x: rect.midX, y: rect.maxY),
                end: CGPoint(x: rect.midX, y: rect.minY),
                options: []
            )

            let aPath = makeAPath(in: rect.size, insetRatio: -0.04)
            ctx.saveGState()
            ctx.addPath(aPath)
            ctx.clip(using: .evenOdd)

            let aColors = [
                CGColor(colorSpace: cs, components: [1.000, 0.533, 0.102, 1.0])!,
                CGColor(colorSpace: cs, components: [1.000, 0.200, 0.467, 1.0])!,
                CGColor(colorSpace: cs, components: [0.388, 0.298, 0.941, 1.0])!
            ] as CFArray
            let aGrad = CGGradient(colorsSpace: cs, colors: aColors, locations: [0.0, 0.5, 1.0])!
            ctx.drawLinearGradient(
                aGrad,
                start: CGPoint(x: rect.width * 0.22, y: rect.height * 0.78),
                end: CGPoint(x: rect.width * 0.78, y: rect.height * 0.22),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
            ctx.restoreGState()

            ctx.addPath(bgPath)
            ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.16])!)
            ctx.setLineWidth(1.0)
            ctx.strokePath()
            ctx.restoreGState()
            return true
        }
    }
}

/// SwiftUI wrapper displaying the crisp full-color Aera custom "A" app icon.
struct AeraIconView: View {
    let size: CGFloat

    var body: some View {
        Image(nsImage: AeraIcon.fullColorNSImage(size: size))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}
