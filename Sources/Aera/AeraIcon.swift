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
            CGColor(colorSpace: cs, components: [0.180, 0.180, 0.192, 1.0])!, // #2E2E31
            CGColor(colorSpace: cs, components: [0.125, 0.125, 0.133, 1.0])!, // #202022
            CGColor(colorSpace: cs, components: [0.078, 0.078, 0.086, 1.0])!  // #141416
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
            CGColor(colorSpace: cs, components: [0.29, 0.66, 1.00, 0.28])!,
            CGColor(colorSpace: cs, components: [0.29, 0.66, 1.00, 0.10])!,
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
            CGColor(colorSpace: cs, components: [0.88, 0.93, 1.00, 0.13])!,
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
            CGColor(colorSpace: cs, components: [0.95, 0.57, 0.24, 0.28])!,
            CGColor(colorSpace: cs, components: [0.95, 0.57, 0.24, 0.10])!,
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

    /// Full-color 3D macOS dark-graphite squircle with two clean luminous Siri-chrome circular waves (no touchpad, no center dot).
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

            // Subtle ambient Siri-inspired luminous mist centered behind the two rings
            let haloCols = [
                CGColor(colorSpace: cs, components: [0.94, 0.96, 1.00, 0.16])!,
                CGColor(colorSpace: cs, components: [0.76, 0.85, 0.98, 0.08])!,
                CGColor(colorSpace: cs, components: [0.98, 0.85, 0.74, 0.04])!,
                CGColor(colorSpace: cs, components: [0.10, 0.10, 0.12, 0.00])!
            ] as CFArray
            let haloGrad = CGGradient(colorsSpace: cs, colors: haloCols, locations: [0.0, 0.35, 0.65, 1.0])!
            ctx.drawRadialGradient(
                haloGrad,
                startCenter: CGPoint(x: cx, y: cy), startRadius: 0,
                endCenter: CGPoint(x: cx, y: cy), endRadius: tileRect.width * 0.46,
                options: [.drawsAfterEndLocation]
            )

            func drawLuminousRing(radius: CGFloat, lineWidth: CGFloat, auraWidth: CGFloat, intensity: CGFloat) {
                let rRect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)
                let ringPath = CGPath(ellipseIn: rRect, transform: nil)

                // Soft dark 3D contact shadow beneath ring on graphite tile
                ctx.saveGState()
                ctx.setShadow(
                    offset: CGSize(width: 0.4 * s, height: -2.4 * s),
                    blur: 4.5 * s,
                    color: CGColor(colorSpace: cs, components: [0.0, 0.0, 0.0, 0.65])!
                )
                ctx.addPath(ringPath)
                ctx.setStrokeColor(CGColor(colorSpace: cs, components: [0.08, 0.08, 0.09, 0.85])!)
                ctx.setLineWidth(lineWidth)
                ctx.strokePath()
                ctx.restoreGState()

                // Soft prismatic warm-peach / cool-ice Siri halo around the circular wave
                ctx.saveGState()
                ctx.setShadow(
                    offset: CGSize(width: -0.6 * s, height: 1.0 * s),
                    blur: 4.8 * s,
                    color: CGColor(colorSpace: cs, components: [0.98, 0.80, 0.62, 0.38 * intensity])!
                )
                ctx.addPath(ringPath)
                ctx.setStrokeColor(CGColor(colorSpace: cs, components: [0.70, 0.85, 1.00, 0.26 * intensity])!)
                ctx.setLineWidth(auraWidth)
                ctx.strokePath()
                ctx.restoreGState()

                // Crisp 3D liquid-chrome ring stroke
                ctx.saveGState()
                ctx.setShadow(
                    offset: CGSize(width: 0, height: -1.1 * s),
                    blur: 3.4 * s,
                    color: CGColor(colorSpace: cs, components: [0.58, 0.80, 1.00, 0.42 * intensity])!
                )
                ctx.beginTransparencyLayer(in: tileRect, auxiliaryInfo: nil)
                ctx.addPath(ringPath)
                ctx.setLineWidth(lineWidth)
                ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1, 1, 1, 1])!)
                ctx.strokePath()
                ctx.setBlendMode(.sourceIn)
                let ringCols = [
                    CGColor(colorSpace: cs, components: [1.00, 1.00, 1.00, 1.00 * intensity])!, // specular white top-left
                    CGColor(colorSpace: cs, components: [0.88, 0.93, 1.00, 0.90 * intensity])!, // cool-chrome mid
                    CGColor(colorSpace: cs, components: [0.98, 0.89, 0.80, 0.74 * intensity])!, // subtle Siri warm sheen
                    CGColor(colorSpace: cs, components: [0.82, 0.86, 0.92, 0.92 * intensity])!  // crisp metallic bottom-right
                ] as CFArray
                let ringGrad = CGGradient(colorsSpace: cs, colors: ringCols, locations: [0.0, 0.36, 0.70, 1.0])!
                ctx.drawLinearGradient(
                    ringGrad,
                    start: CGPoint(x: cx - radius, y: cy + radius),
                    end: CGPoint(x: cx + radius, y: cy - radius),
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
                ctx.endTransparencyLayer()
                ctx.restoreGState()
            }

            // Two clean, balanced concentric circular waves (outer + inner, zero touchpad, zero center dot)
            drawLuminousRing(radius: 19.2 * s, lineWidth: 2.35 * s, auraWidth: 4.8 * s, intensity: 0.86)
            drawLuminousRing(radius: 10.6 * s, lineWidth: 2.65 * s, auraWidth: 5.2 * s, intensity: 1.00)

            ctx.restoreGState()
            drawSquircleBevelRim(in: ctx, tileRect: tileRect, bgPath: bgPath, cs: cs)
            return true
        }
    }
}

struct AeraIconView: View {
    let size: CGFloat

    var body: some View {
        Image(nsImage: AeraIcon.fullColorNSImage(size: max(size * 2, 64), padded: false))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}
