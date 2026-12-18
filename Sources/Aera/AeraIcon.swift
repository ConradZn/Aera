import AppKit
import SwiftUI
import CoreGraphics

/// Renders the 3D macOS dark-graphite & machined-chrome touchpad + Siri double-tap wave icon for Aera.
enum AeraIcon {
    private static func mapPoint(_ x: CGFloat, _ y: CGFloat, in rect: CGRect) -> CGPoint {
        let sx = rect.width / 64.0
        let sy = rect.height / 64.0
        return CGPoint(x: rect.minX + x * sx, y: rect.minY + (64.0 - y) * sy)
    }

    /// Clean minimalist menu bar glyph: two concentric circular double-tap ripple rings.
    static func menuBarImage(isTouching: Bool, isDragging: Bool, isWarning: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let active = isTouching || isDragging
        let img = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let cx = rect.midX, cy = rect.midY
            ctx.saveGState()
            if active {
                ctx.setStrokeColor(CGColor(colorSpace: cs, components: [0.92, 0.96, 1.0, 1.0])!)
            } else {
                ctx.setStrokeColor(NSColor.labelColor.cgColor)
            }
            ctx.setLineWidth(1.4)
            ctx.addEllipse(in: CGRect(x: cx - 6.6, y: cy - 6.6, width: 13.2, height: 13.2))
            ctx.strokePath()
            ctx.setLineWidth(1.5)
            ctx.addEllipse(in: CGRect(x: cx - 3.3, y: cy - 3.3, width: 6.6, height: 6.6))
            ctx.strokePath()
            ctx.restoreGState()

            if isWarning && !active {
                let dotRect = CGRect(x: rect.maxX - 4.8, y: 1.5, width: 4.0, height: 4.0)
                ctx.addEllipse(in: dotRect)
                ctx.setFillColor(NSColor.systemOrange.cgColor)
                ctx.fillPath()
            }
            return true
        }
        img.isTemplate = (!active && !isWarning)
        return img
    }

    /// Draws the exact Apple macOS dark-mode matte graphite squircle tile.
    private static func drawMacOSGraphiteSquircle(in ctx: CGContext, rect: CGRect, padded: Bool, cs: CGColorSpace) -> (CGRect, CGPath) {
        let inset = padded ? rect.width * 0.0975 : 0.5
        let tileRect = rect.insetBy(dx: inset, dy: inset)
        let cornerR = tileRect.width * 0.225
        let bgPath = CGPath(roundedRect: tileRect, cornerWidth: cornerR, cornerHeight: cornerR, transform: nil)

        if padded {
            ctx.saveGState()
            ctx.setShadow(
                offset: CGSize(width: 0, height: -rect.width * 0.020),
                blur: rect.width * 0.038,
                color: CGColor(colorSpace: cs, components: [0.0, 0.0, 0.0, 0.58])!
            )
            ctx.addPath(bgPath)
            ctx.setFillColor(CGColor(colorSpace: cs, components: [0.11, 0.11, 0.12, 1.0])!)
            ctx.fillPath()
            ctx.restoreGState()
        }

        ctx.saveGState()
        ctx.addPath(bgPath)
        ctx.clip()

        // Authentic macOS Dark Mode icon graphite grey (#2C2C2E top -> #1E1E20 mid -> #131315 bottom)
        let bgCols = [
            CGColor(colorSpace: cs, components: [0.165, 0.165, 0.180, 1.0])!, // #2E2E31
            CGColor(colorSpace: cs, components: [0.095, 0.095, 0.106, 1.0])!, // #202022
            CGColor(colorSpace: cs, components: [0.038, 0.038, 0.044, 1.0])!  // #141416
        ] as CFArray
        let bgGrad = CGGradient(colorsSpace: cs, colors: bgCols, locations: [0.0, 0.52, 1.0])!
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: tileRect.midX, y: tileRect.maxY),
            end: CGPoint(x: tileRect.midX, y: tileRect.minY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )

        // Subtle overhead softbox diffuse sheen (matches Reference 1 & macOS native dark icons)
        let sheenCenter = CGPoint(x: tileRect.midX, y: tileRect.maxY - tileRect.height * 0.12)
        let sheenCols = [
            CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.08])!,
            CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.02])!,
            CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.00])!
        ] as CFArray
        let sheen = CGGradient(colorsSpace: cs, colors: sheenCols, locations: [0.0, 0.45, 1.0])!
        ctx.drawRadialGradient(
            sheen,
            startCenter: sheenCenter, startRadius: 0,
            endCenter: sheenCenter, endRadius: tileRect.width * 0.65,
            options: [.drawsAfterEndLocation]
        )

        // Subtle PrismUI V3 bottom atmospheric gradient wash (wallpaper ice-blue -> mist -> warm amber, weak & refined)
        let leftGlowCenter = CGPoint(x: tileRect.minX + tileRect.width * 0.22, y: tileRect.minY - tileRect.height * 0.02)
        let leftGlowCols = [
            CGColor(colorSpace: cs, components: [0.29, 0.66, 1.00, 0.00])!,
            CGColor(colorSpace: cs, components: [0.29, 0.66, 1.00, 0.00])!,
            CGColor(colorSpace: cs, components: [0.29, 0.66, 1.00, 0.00])!
        ] as CFArray
        let leftGlow = CGGradient(colorsSpace: cs, colors: leftGlowCols, locations: [0.0, 0.48, 1.0])!
        ctx.drawRadialGradient(
            leftGlow,
            startCenter: leftGlowCenter, startRadius: 0,
            endCenter: leftGlowCenter, endRadius: tileRect.width * 0.56,
            options: [.drawsAfterEndLocation]
        )

        let midGlowCenter = CGPoint(x: tileRect.midX, y: tileRect.minY - tileRect.height * 0.04)
        let midGlowCols = [
            CGColor(colorSpace: cs, components: [0.88, 0.93, 1.00, 0.00])!,
            CGColor(colorSpace: cs, components: [0.88, 0.93, 1.00, 0.00])!
        ] as CFArray
        let midGlow = CGGradient(colorsSpace: cs, colors: midGlowCols, locations: [0.0, 1.0])!
        ctx.drawRadialGradient(
            midGlow,
            startCenter: midGlowCenter, startRadius: 0,
            endCenter: midGlowCenter, endRadius: tileRect.width * 0.40,
            options: [.drawsAfterEndLocation]
        )

        let rightGlowCenter = CGPoint(x: tileRect.maxX - tileRect.width * 0.22, y: tileRect.minY - tileRect.height * 0.02)
        let rightGlowCols = [
            CGColor(colorSpace: cs, components: [0.95, 0.57, 0.24, 0.00])!,
            CGColor(colorSpace: cs, components: [0.95, 0.57, 0.24, 0.00])!,
            CGColor(colorSpace: cs, components: [0.95, 0.57, 0.24, 0.00])!
        ] as CFArray
        let rightGlow = CGGradient(colorsSpace: cs, colors: rightGlowCols, locations: [0.0, 0.48, 1.0])!
        ctx.drawRadialGradient(
            rightGlow,
            startCenter: rightGlowCenter, startRadius: 0,
            endCenter: rightGlowCenter, endRadius: tileRect.width * 0.56,
            options: [.drawsAfterEndLocation]
        )

        ctx.restoreGState()
        return (tileRect, bgPath)
    }

    /// Draws the subtle 3D macOS specular rim around the squircle.
    private static func drawSquircleBevelRim(in ctx: CGContext, tileRect: CGRect, bgPath: CGPath, cs: CGColorSpace) {
        ctx.saveGState()
        ctx.addPath(bgPath)
        ctx.clip()

        let rimW = max(1.0, tileRect.width * (1.25 / 64.0))
        ctx.beginTransparencyLayer(in: tileRect, auxiliaryInfo: nil)
        ctx.addPath(bgPath)
        ctx.setLineWidth(rimW * 2.0)
        ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1, 1, 1, 1])!)
        ctx.strokePath()
        ctx.setBlendMode(.sourceIn)
        let rimCols = [
            CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.24])!,
            CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.07])!,
            CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.04])!
        ] as CFArray
        let rimGrad = CGGradient(colorsSpace: cs, colors: rimCols, locations: [0.0, 0.45, 1.0])!
        ctx.drawLinearGradient(
            rimGrad,
            start: CGPoint(x: tileRect.midX, y: tileRect.maxY),
            end: CGPoint(x: tileRect.midX, y: tileRect.minY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }

    /// Renders a razor-sharp 3D machined brushed-chrome solid shape (matching LenSMC, Glyph & SharpScaler).
    private static func draw3DChromeShape(
        _ path: CGPath,
        evenOdd: Bool,
        in ctx: CGContext,
        tileRect: CGRect,
        cs: CGColorSpace,
        gradStart: CGPoint,
        gradEnd: CGPoint,
        brightTop: Bool
    ) {
        let s = tileRect.width / 64.0
        let fillRule: CGPathFillRule = evenOdd ? .evenOdd : .winding

        // 1. Deep dark ambient drop shadow on the graphite tile
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0.6 * s, height: -3.2 * s),
            blur: 5.4 * s,
            color: CGColor(colorSpace: cs, components: [0.0, 0.0, 0.0, 0.74])!
        )
        ctx.addPath(path)
        ctx.setFillColor(CGColor(colorSpace: cs, components: [0.08, 0.08, 0.09, 1.0])!)
        ctx.fillPath(using: fillRule)
        ctx.restoreGState()

        // 2. Crisp 3D metallic underside extrusion (machined bevel thickness)
        ctx.saveGState()
        ctx.translateBy(x: 0.0, y: 0.0)
        ctx.addPath(path)
        ctx.setFillColor(CGColor(colorSpace: cs, components: [0.975, 0.975, 0.985, 1.0])!)
        ctx.fillPath(using: fillRule)
        ctx.restoreGState()

        // 3. Main 4-stop brushed aluminum / machined silver metallic face
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip(using: fillRule)
        let cols: [CGColor] = brightTop ? [
            CGColor(colorSpace: cs, components: [1.000, 1.000, 1.000, 1.0])!, // specular white highlight
            CGColor(colorSpace: cs, components: [0.975, 0.975, 0.985, 1.0])!, // satin aluminum
            CGColor(colorSpace: cs, components: [0.675, 0.682, 0.718, 1.0])!, // brushed silver mid
            CGColor(colorSpace: cs, components: [0.435, 0.442, 0.485, 1.0])!  // deep titanium shadow
        ] : [
            CGColor(colorSpace: cs, components: [0.960, 0.966, 0.980, 1.0])!,
            CGColor(colorSpace: cs, components: [0.810, 0.816, 0.848, 1.0])!,
            CGColor(colorSpace: cs, components: [0.585, 0.592, 0.635, 1.0])!,
            CGColor(colorSpace: cs, components: [0.375, 0.384, 0.425, 1.0])!
        ]
        let grad = CGGradient(colorsSpace: cs, colors: cols as CFArray, locations: [0.0, 0.34, 0.72, 1.0])!
        ctx.drawLinearGradient(grad, start: gradStart, end: gradEnd, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])

        // 4. Crisp machined specular inner rim highlight
        ctx.addPath(path)
        ctx.setLineWidth(1.35 * s)
        ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.52])!)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func ringPath(cx: CGFloat, cy: CGFloat, outerR: CGFloat, innerR: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.addEllipse(in: CGRect(x: cx - outerR, y: cy - outerR, width: outerR * 2, height: outerR * 2))
        p.addEllipse(in: CGRect(x: cx - innerR, y: cy - innerR, width: innerR * 2, height: innerR * 2))
        return p
    }

    /// Full-color 3D macOS dark-graphite squircle with razor-sharp machined 3D brushed-silver concentric touch rings & center dot.
    static func fullColorNSImage(size: CGFloat, padded: Bool = false) -> NSImage {
        let nsSize = NSSize(width: size, height: size)
        return NSImage(size: nsSize, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let (tileRect, bgPath) = drawMacOSGraphiteSquircle(in: ctx, rect: rect, padded: padded, cs: cs)
            let s = tileRect.width / 64.0
            let cx = tileRect.midX
            let cy = tileRect.midY

            ctx.saveGState()
            ctx.addPath(bgPath)
            ctx.clip()

            // Outer machined brushed-silver ring
            let outerR = 21.2 * s
            let outerRing = ringPath(cx: cx, cy: cy, outerR: outerR, innerR: 17.0 * s)
            draw3DChromeShape(
                outerRing,
                evenOdd: true,
                in: ctx,
                tileRect: tileRect,
                cs: cs,
                gradStart: CGPoint(x: cx - outerR * 0.55, y: cy + outerR),
                gradEnd: CGPoint(x: cx + outerR * 0.55, y: cy - outerR),
                brightTop: false
            )

            // Inner machined brushed-silver ring
            let innerR = 13.0 * s
            let innerRing = ringPath(cx: cx, cy: cy, outerR: innerR, innerR: 9.0 * s)
            draw3DChromeShape(
                innerRing,
                evenOdd: true,
                in: ctx,
                tileRect: tileRect,
                cs: cs,
                gradStart: CGPoint(x: cx - innerR * 0.55, y: cy + innerR),
                gradEnd: CGPoint(x: cx + innerR * 0.55, y: cy - innerR),
                brightTop: true
            )

            // Solid domed 3D brushed-silver touch core dot
            let dotR = 4.6 * s
            let dotPath = CGPath(ellipseIn: CGRect(x: cx - dotR, y: cy - dotR, width: dotR * 2, height: dotR * 2), transform: nil)
            draw3DChromeShape(
                dotPath,
                evenOdd: false,
                in: ctx,
                tileRect: tileRect,
                cs: cs,
                gradStart: CGPoint(x: cx - dotR * 0.5, y: cy + dotR),
                gradEnd: CGPoint(x: cx + dotR * 0.5, y: cy - dotR),
                brightTop: true
            )

            ctx.restoreGState()
            drawSquircleBevelRim(in: ctx, tileRect: tileRect, bgPath: bgPath, cs: cs)
            return true
        }
    }
}

struct AeraIconView: View {
    let size: CGFloat

    private static let cachedBundleIcon: NSImage? = {
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns") {
            return NSImage(contentsOf: url)
        }
        return nil
    }()

    var body: some View {
        if let img = Self.cachedBundleIcon {
            Image(nsImage: img)
                .resizable()
                .interpolation(.high)
                .frame(width: size / 0.805, height: size / 0.805)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.265, style: .continuous))
        } else {
            Image(nsImage: AeraIcon.fullColorNSImage(size: max(size * 2, 64), padded: false))
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
        }
    }
}
