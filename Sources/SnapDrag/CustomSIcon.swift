import AppKit
import SwiftUI
import CoreGraphics

/// Renders the bespoke sculpted kinetic "S" logo used across SnapDrag:
/// - Monochrome Retina template vector for the macOS menu bar
/// - Full-color dark-charcoal + orange/pink/violet gradient squircle for the panel UI
enum CustomSIcon {
    /// Builds the exact custom beveled-terminal "S" path scaled to `size` in CoreGraphics y-up coordinates.
    static func makeSPath(in size: CGSize, insetRatio: CGFloat = 0.0) -> CGPath {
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
            let slant: CGFloat = -0.115
            let sx = cx + dx - dy * slant
            let sy = cy + dy
            return CGPoint(x: ox + sx * scale, y: oy + (1024.0 - sy) * scale)
        }

        func m(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            pt(1024.0 - x, 1024.0 - y)
        }

        p.move(to: pt(698, 304))
        p.addLine(to: pt(604, 372))
        p.addCurve(to: pt(516, 336), control1: pt(584, 344), control2: pt(554, 336))
        p.addCurve(to: pt(422, 390), control1: pt(462, 336), control2: pt(422, 356))
        p.addCurve(to: pt(532, 464), control1: pt(422, 428), control2: pt(462, 444))
        p.addCurve(to: pt(716, 616), control1: pt(636, 492), control2: pt(716, 534))
        p.addCurve(to: pt(512, 774), control1: pt(716, 718), control2: pt(634, 774))
        p.addCurve(to: m(698, 304), control1: pt(424, 774), control2: pt(358, 750))
        p.addLine(to: m(604, 372))
        p.addCurve(to: m(516, 336), control1: m(584, 344), control2: m(554, 336))
        p.addCurve(to: m(422, 390), control1: m(462, 336), control2: m(422, 356))
        p.addCurve(to: m(532, 464), control1: m(422, 428), control2: m(462, 444))
        p.addCurve(to: m(716, 616), control1: m(636, 492), control2: m(716, 534))
        p.addCurve(to: m(512, 774), control1: m(716, 718), control2: m(634, 774))
        p.addCurve(to: pt(698, 304), control1: m(424, 774), control2: m(358, 750))
        p.closeSubpath()
        return p
    }

    /// Crisp monochrome Retina template image of the custom "S" for the macOS menu bar.
    static func menuBarImage(isDragging: Bool, isWarning: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            // Draw the custom S bold & crisp inside the 18x18 menu bar box
            let sPath = makeSPath(in: CGSize(width: 24, height: 24))
            ctx.saveGState()
            ctx.translateBy(x: -3.0, y: -3.0)
            ctx.addPath(sPath)
            ctx.setFillColor(NSColor.labelColor.cgColor)
            ctx.fillPath()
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

    /// Full-color SnapDrag squircle icon (dark charcoal + orange/magenta/violet gradient S).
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

            let sPath = makeSPath(in: rect.size, insetRatio: -0.04)
            ctx.saveGState()
            ctx.addPath(sPath)
            ctx.clip()

            let sColors = [
                CGColor(colorSpace: cs, components: [1.000, 0.533, 0.102, 1.0])!,
                CGColor(colorSpace: cs, components: [1.000, 0.200, 0.467, 1.0])!,
                CGColor(colorSpace: cs, components: [0.388, 0.298, 0.941, 1.0])!
            ] as CFArray
            let sGrad = CGGradient(colorsSpace: cs, colors: sColors, locations: [0.0, 0.5, 1.0])!
            ctx.drawLinearGradient(
                sGrad,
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

/// SwiftUI wrapper displaying the crisp full-color SnapDrag custom "S" app icon.
struct CustomSIconView: View {
    let size: CGFloat

    var body: some View {
        Image(nsImage: CustomSIcon.fullColorNSImage(size: size))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}
