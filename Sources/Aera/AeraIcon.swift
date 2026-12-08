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

    /// Clean minimalist menu bar glyph: sleek rounded touchpad frame + double-tap wave crest.
    static func menuBarImage(isTouching: Bool, isDragging: Bool, isWarning: Bool) -> NSImage {
        let size = NSSize(width: 20, height: 18)
        let active = isTouching || isDragging
        let img = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let padRect = CGRect(x: 1.8, y: 2.8, width: 16.4, height: 12.4)
            let padPath = CGPath(roundedRect: padRect, cornerWidth: 3.1, cornerHeight: 3.1, transform: nil)
            ctx.addPath(padPath)
            ctx.setStrokeColor(NSColor.labelColor.cgColor)
            ctx.setLineWidth(1.45)
            ctx.strokePath()

            // Flowing Siri-inspired wave inside the touchpad
            let wave = CGMutablePath()
            wave.move(to: CGPoint(x: padRect.minX + 2.6, y: padRect.midY - 0.5))
            wave.addCurve(
                to: CGPoint(x: padRect.midX, y: padRect.midY + 1.8),
                control1: CGPoint(x: padRect.minX + 5.2, y: padRect.midY - 0.5),
                control2: CGPoint(x: padRect.midX - 2.2, y: padRect.midY + 2.1)
            )
            wave.addCurve(
                to: CGPoint(x: padRect.maxX - 2.6, y: padRect.midY - 0.5),
                control1: CGPoint(x: padRect.midX + 2.2, y: padRect.midY + 1.5),
                control2: CGPoint(x: padRect.maxX - 5.2, y: padRect.midY - 0.5)
            )
            ctx.saveGState()
            ctx.addPath(wave)
            ctx.setLineCap(.round)
            ctx.setLineWidth(active ? 2.0 : 1.55)
            if active {
                ctx.setStrokeColor(CGColor(colorSpace: cs, components: [0.92, 0.96, 1.0, 1.0])!)
            } else {
                ctx.setStrokeColor(NSColor.labelColor.cgColor)
            }
            ctx.strokePath()
            ctx.restoreGState()

            if isWarning && !active {
                let dotRect = CGRect(x: rect.maxX - 5.0, y: 1.5, width: 4.2, height: 4.2)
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

    /// Full-color 3D macOS dark-graphite squircle with machined 3D touchpad + luminous Siri double-tap wave.
    static func fullColorNSImage(size: CGFloat, padded: Bool = false) -> NSImage {
        let nsSize = NSSize(width: size, height: size)
        return NSImage(size: nsSize, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let (tileRect, bgPath) = drawMacOSGraphiteSquircle(in: ctx, rect: rect, padded: padded, cs: cs)
            let s = tileRect.width / 64.0

            ctx.saveGState()
            ctx.addPath(bgPath)
            ctx.clip()

            // 1. Sleek 3D Machined Aluminum / Dark Glass Touchpad Slab centered in the squircle
            let padRect = CGRect(
                x: tileRect.minX + 10.5 * s,
                y: tileRect.minY + 15.0 * s,
                width: 43.0 * s,
                height: 34.0 * s
            )
            let padR = 8.2 * s
            let padPath = CGPath(roundedRect: padRect, cornerWidth: padR, cornerHeight: padR, transform: nil)

            // Deep 3D drop shadow under the touchpad slab
            ctx.saveGState()
            ctx.setShadow(
                offset: CGSize(width: 0, height: -3.2 * s),
                blur: 6.5 * s,
                color: CGColor(colorSpace: cs, components: [0.0, 0.0, 0.0, 0.65])!
            )
            ctx.addPath(padPath)
            ctx.setFillColor(CGColor(colorSpace: cs, components: [0.09, 0.09, 0.10, 1.0])!)
            ctx.fillPath()
            ctx.restoreGState()

            // Machined 3D metallic outer chassis bevel of touchpad
            ctx.saveGState()
            ctx.addPath(padPath)
            ctx.clip()
            let padBgCols = [
                CGColor(colorSpace: cs, components: [0.165, 0.168, 0.180, 1.0])!, // top satin dark glass
                CGColor(colorSpace: cs, components: [0.105, 0.107, 0.116, 1.0])!, // mid
                CGColor(colorSpace: cs, components: [0.068, 0.070, 0.078, 1.0])!  // deep bottom
            ] as CFArray
            let padBgGrad = CGGradient(colorsSpace: cs, colors: padBgCols, locations: [0.0, 0.50, 1.0])!
            ctx.drawLinearGradient(
                padBgGrad,
                start: CGPoint(x: padRect.midX, y: padRect.maxY),
                end: CGPoint(x: padRect.midX, y: padRect.minY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )

            // Soft Siri-inspired luminous double-tap glow pool centered inside the touchpad
            let glowCenter = CGPoint(x: padRect.midX, y: padRect.midY + 0.5 * s)
            let haloCols = [
                CGColor(colorSpace: cs, components: [0.95, 0.97, 1.00, 0.34])!,
                CGColor(colorSpace: cs, components: [0.76, 0.85, 0.98, 0.16])!,
                CGColor(colorSpace: cs, components: [0.96, 0.84, 0.72, 0.07])!,
                CGColor(colorSpace: cs, components: [0.10, 0.10, 0.12, 0.00])!
            ] as CFArray
            let haloGrad = CGGradient(colorsSpace: cs, colors: haloCols, locations: [0.0, 0.32, 0.62, 1.0])!
            ctx.drawRadialGradient(
                haloGrad,
                startCenter: glowCenter, startRadius: 0,
                endCenter: glowCenter, endRadius: padRect.width * 0.52,
                options: [.drawsAfterEndLocation]
            )

            // Secondary harmonic echo wave (glides smoothly edge-to-edge inside touchpad with zero clipped endcaps)
            func makeWavePath(yOffset: CGFloat, amp: CGFloat, phaseShift: CGFloat) -> CGPath {
                let p = CGMutablePath()
                let x0 = padRect.minX - 2.0 * s
                let x1 = padRect.maxX + 2.0 * s
                let midY = padRect.midY + yOffset * s
                let steps = 72
                for idx in 0...steps {
                    let t = CGFloat(idx) / CGFloat(steps)
                    let x = x0 + (x1 - x0) * t
                    let env = sin(t * .pi)
                    let y = midY + sin((t - 0.5) * .pi * 2.15 + phaseShift) * amp * s * (0.28 + 0.72 * env * env)
                    if idx == 0 { p.move(to: CGPoint(x: x, y: y)) }
                    else { p.addLine(to: CGPoint(x: x, y: y)) }
                }
                return p
            }

            let wave1 = makeWavePath(yOffset: 0.4, amp: 5.8, phaseShift: 0.0)
            let wave2 = makeWavePath(yOffset: -1.4, amp: 3.6, phaseShift: -0.65)

            // Subtle warm-peach / cool-ice prismatic aura around primary wave crest (matching Siri Reference 2)
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: 0.8 * s), blur: 5.5 * s, color: CGColor(colorSpace: cs, components: [0.98, 0.80, 0.62, 0.50])!)
            ctx.beginTransparencyLayer(in: padRect, auxiliaryInfo: nil)
            ctx.addPath(wave1)
            ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1, 1, 1, 1])!)
            ctx.setLineWidth(4.0 * s)
            ctx.setLineCap(.round)
            ctx.strokePath()
            ctx.setBlendMode(.sourceIn)
            let auraCols = [
                CGColor(colorSpace: cs, components: [0.72, 0.86, 1.00, 0.00])!,
                CGColor(colorSpace: cs, components: [0.72, 0.86, 1.00, 0.42])!,
                CGColor(colorSpace: cs, components: [1.00, 0.90, 0.78, 0.48])!,
                CGColor(colorSpace: cs, components: [0.72, 0.86, 1.00, 0.00])!
            ] as CFArray
            let auraGrad = CGGradient(colorsSpace: cs, colors: auraCols, locations: [0.0, 0.28, 0.72, 1.0])!
            ctx.drawLinearGradient(auraGrad, start: CGPoint(x: padRect.minX, y: padRect.midY), end: CGPoint(x: padRect.maxX, y: padRect.midY), options: [])
            ctx.endTransparencyLayer()
            ctx.restoreGState()

            // Secondary harmonic echo ribbon (represents the 2nd tap in double-tap)
            ctx.saveGState()
            ctx.beginTransparencyLayer(in: padRect, auxiliaryInfo: nil)
            ctx.addPath(wave2)
            ctx.setLineWidth(1.35 * s)
            ctx.setLineCap(.round)
            ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1, 1, 1, 1])!)
            ctx.strokePath()
            ctx.setBlendMode(.sourceIn)
            let w2Cols = [
                CGColor(colorSpace: cs, components: [0.80, 0.84, 0.90, 0.00])!,
                CGColor(colorSpace: cs, components: [0.85, 0.90, 0.98, 0.55])!,
                CGColor(colorSpace: cs, components: [0.98, 0.98, 1.00, 0.60])!,
                CGColor(colorSpace: cs, components: [0.80, 0.84, 0.90, 0.00])!
            ] as CFArray
            let w2Grad = CGGradient(colorsSpace: cs, colors: w2Cols, locations: [0.0, 0.30, 0.70, 1.0])!
            ctx.drawLinearGradient(
                w2Grad,
                start: CGPoint(x: padRect.minX, y: padRect.midY),
                end: CGPoint(x: padRect.maxX, y: padRect.midY),
                options: []
            )
            ctx.endTransparencyLayer()
            ctx.restoreGState()

            // Primary luminous 3D Siri-style liquid-chrome wave ribbon
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -1.2 * s), blur: 4.0 * s, color: CGColor(colorSpace: cs, components: [0.55, 0.78, 1.00, 0.52])!)
            ctx.beginTransparencyLayer(in: padRect, auxiliaryInfo: nil)
            ctx.addPath(wave1)
            ctx.setLineWidth(2.35 * s)
            ctx.setLineCap(.round)
            ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1, 1, 1, 1])!)
            ctx.strokePath()
            ctx.setBlendMode(.sourceIn)
            let w1Cols = [
                CGColor(colorSpace: cs, components: [0.85, 0.88, 0.94, 0.00])!,
                CGColor(colorSpace: cs, components: [0.92, 0.96, 1.00, 0.92])!,
                CGColor(colorSpace: cs, components: [1.00, 1.00, 1.00, 1.00])!,
                CGColor(colorSpace: cs, components: [0.86, 0.92, 1.00, 0.92])!,
                CGColor(colorSpace: cs, components: [0.85, 0.88, 0.94, 0.00])!
            ] as CFArray
            let w1Grad = CGGradient(colorsSpace: cs, colors: w1Cols, locations: [0.0, 0.22, 0.50, 0.78, 1.0])!
            ctx.drawLinearGradient(
                w1Grad,
                start: CGPoint(x: padRect.minX, y: padRect.midY),
                end: CGPoint(x: padRect.maxX, y: padRect.midY),
                options: []
            )
            ctx.endTransparencyLayer()
            ctx.restoreGState()

            // Subtle machined top glass reflection across the upper touchpad surface
            let glassGradCols = [
                CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.11])!,
                CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.00])!
            ] as CFArray
            let glassGrad = CGGradient(colorsSpace: cs, colors: glassGradCols, locations: [0.0, 1.0])!
            ctx.drawLinearGradient(
                glassGrad,
                start: CGPoint(x: padRect.midX, y: padRect.maxY),
                end: CGPoint(x: padRect.midX, y: padRect.midY + 4 * s),
                options: []
            )
            ctx.restoreGState()

            // Crisp machined 3D chrome bevel rim around the touchpad slab
            ctx.saveGState()
            ctx.beginTransparencyLayer(in: tileRect, auxiliaryInfo: nil)
            ctx.addPath(padPath)
            ctx.setLineWidth(1.15 * s)
            ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1, 1, 1, 1])!)
            ctx.strokePath()
            ctx.setBlendMode(.sourceIn)
            let padRimCols = [
                CGColor(colorSpace: cs, components: [1.00, 1.00, 1.00, 0.52])!, // bright machined top chamfer
                CGColor(colorSpace: cs, components: [0.75, 0.76, 0.80, 0.24])!,
                CGColor(colorSpace: cs, components: [0.55, 0.56, 0.62, 0.18])!,
                CGColor(colorSpace: cs, components: [0.92, 0.93, 0.96, 0.34])!  // subtle bottom bounce light
            ] as CFArray
            let padRimGrad = CGGradient(colorsSpace: cs, colors: padRimCols, locations: [0.0, 0.35, 0.75, 1.0])!
            ctx.drawLinearGradient(
                padRimGrad,
                start: CGPoint(x: padRect.midX, y: padRect.maxY),
                end: CGPoint(x: padRect.midX, y: padRect.minY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
            ctx.endTransparencyLayer()
            ctx.restoreGState()

            ctx.restoreGState()
            drawSquircleBevelRim(in: ctx, tileRect: tileRect, bgPath: bgPath, cs: cs)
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
