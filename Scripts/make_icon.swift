import Cocoa
import CoreGraphics
import ImageIO

func renderIconCGImage(pixelSize: Int) -> CGImage? {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let scale = CGFloat(pixelSize) / 1024.0
    ctx.scaleBy(x: scale, y: scale)

    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx

    // 1. Official Apple macOS Icon Grid Squircle (824x824 inside 1024x1024)
    let bodyRect = NSRect(x: 100, y: 100, width: 824, height: 824)
    let cornerRadius: CGFloat = 185.0
    let squircle = NSBezierPath(roundedRect: bodyRect, xRadius: cornerRadius, yRadius: cornerRadius)

    // Soft Apple light-platter drop shadow (makes white icon pop cleanly against light Finder windows)
    if pixelSize >= 32 {
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -13),
            blur: 26,
            color: NSColor(srgbRed: 0.05, green: 0.08, blue: 0.14, alpha: 0.22).cgColor
        )
        NSColor.white.setFill()
        squircle.fill()
        ctx.restoreGState()
    }

    ctx.saveGState()
    squircle.addClip()

    // 2. Silky Ceramic White -> Soft Pearl Base Gradient
    let bgColors = [
        NSColor(srgbRed: 1.00, green: 1.00, blue: 1.00, alpha: 1.0).cgColor,
        NSColor(srgbRed: 0.94, green: 0.955, blue: 0.975, alpha: 1.0).cgColor
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: 512, y: 924),
            end: CGPoint(x: 512, y: 100),
            options: []
        )
    }

    let center = CGPoint(x: 512, y: 512)

    // 3. Precision Braun / Apple Watch Ceramic Gray Dial Ticks
    if pixelSize >= 64 {
        for i in 0..<36 {
            let angle = CGFloat(i) * (.pi * 2.0 / 36.0)
            let isMajor = (i % 3 == 0)
            let rInner: CGFloat = isMajor ? 336.0 : 344.0
            let rOuter: CGFloat = 356.0
            let p1 = CGPoint(x: center.x + cos(angle) * rInner, y: center.y + sin(angle) * rInner)
            let p2 = CGPoint(x: center.x + cos(angle) * rOuter, y: center.y + sin(angle) * rOuter)

            ctx.setStrokeColor(NSColor(srgbRed: 0.25, green: 0.28, blue: 0.34, alpha: isMajor ? 0.26 : 0.12).cgColor)
            ctx.setLineWidth(isMajor ? 5.0 : 3.0)
            ctx.setLineCap(.round)
            ctx.move(to: p1)
            ctx.addLine(to: p2)
            ctx.strokePath()
        }
    }

    func drawGradientRing(radius: CGFloat, lineWidth: CGFloat, sweepDegrees: CGFloat, startCol: NSColor, endCol: NSColor, trackAlpha: CGFloat) {
        // Subtle tinted track ring on white ceramic dial
        ctx.saveGState()
        ctx.setStrokeColor(startCol.withAlphaComponent(trackAlpha).cgColor)
        ctx.setLineWidth(lineWidth)
        ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        ctx.strokePath()
        ctx.restoreGState()

        let startRad = CGFloat.pi * 0.5
        let endRad = startRad - (sweepDegrees * .pi / 180.0)

        // Soft dimensional elevation shadow beneath active ring
        if pixelSize >= 64 {
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 12, color: startCol.withAlphaComponent(0.28).cgColor)
            ctx.setStrokeColor(startCol.withAlphaComponent(0.5).cgColor)
            ctx.setLineWidth(lineWidth * 0.85)
            ctx.setLineCap(.round)
            ctx.addArc(center: center, radius: radius, startAngle: startRad, endAngle: endRad, clockwise: true)
            ctx.strokePath()
            ctx.restoreGState()
        }

        // Crisp Gradient Arc
        ctx.saveGState()
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)
        ctx.addArc(center: center, radius: radius, startAngle: startRad, endAngle: endRad, clockwise: true)
        ctx.replacePathWithStrokedPath()
        ctx.clip()

        let gradCols = [startCol.cgColor, endCol.cgColor] as CFArray
        if let grad = CGGradient(colorsSpace: colorSpace, colors: gradCols, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: center.x - radius, y: center.y + radius),
                end: CGPoint(x: center.x + radius, y: center.y - radius),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()
    }

    // 4. Three Concentric Performance Rings (Rich Apple Light-Mode Palette)
    let ringW: CGFloat = 50.0
    // Outer: CPU (Apple System Blue -> Sky Cyan)
    drawGradientRing(
        radius: 282.0, lineWidth: ringW, sweepDegrees: 255.0,
        startCol: NSColor(srgbRed: 0.00, green: 0.46, blue: 1.00, alpha: 1.0),
        endCol:   NSColor(srgbRed: 0.16, green: 0.72, blue: 0.96, alpha: 1.0),
        trackAlpha: 0.12
    )
    // Middle: Memory / GPU (Apple System Green -> Mint)
    drawGradientRing(
        radius: 212.0, lineWidth: ringW, sweepDegrees: 198.0,
        startCol: NSColor(srgbRed: 0.14, green: 0.76, blue: 0.32, alpha: 1.0),
        endCol:   NSColor(srgbRed: 0.24, green: 0.86, blue: 0.52, alpha: 1.0),
        trackAlpha: 0.13
    )
    // Inner: Thermal (Apple System Orange -> Coral Red)
    drawGradientRing(
        radius: 142.0, lineWidth: ringW, sweepDegrees: 138.0,
        startCol: NSColor(srgbRed: 1.00, green: 0.56, blue: 0.00, alpha: 1.0),
        endCol:   NSColor(srgbRed: 1.00, green: 0.23, blue: 0.28, alpha: 1.0),
        trackAlpha: 0.13
    )

    // 5. Crisp Apple Space-Graphite Center Pulse Waveform
    let pulsePath = NSBezierPath()
    pulsePath.move(to: NSPoint(x: 454, y: 512))
    pulsePath.line(to: NSPoint(x: 482, y: 512))
    pulsePath.line(to: NSPoint(x: 498, y: 552))
    pulsePath.line(to: NSPoint(x: 522, y: 468))
    pulsePath.line(to: NSPoint(x: 540, y: 512))
    pulsePath.line(to: NSPoint(x: 570, y: 512))
    pulsePath.lineWidth = 17.0
    pulsePath.lineCapStyle = .round
    pulsePath.lineJoinStyle = .round
    NSColor(srgbRed: 0.12, green: 0.15, blue: 0.20, alpha: 0.92).setStroke()
    pulsePath.stroke()

    // 6. Subtle Hairline Ceramic Edge Definition
    let edgeBorder = NSBezierPath(roundedRect: bodyRect.insetBy(dx: 1.5, dy: 1.5), xRadius: cornerRadius - 1.5, yRadius: cornerRadius - 1.5)
    edgeBorder.lineWidth = 3.0
    NSColor(srgbRed: 0.0, green: 0.05, blue: 0.12, alpha: 0.08).setStroke()
    edgeBorder.stroke()

    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()

    return ctx.makeImage()
}

let sizes = [16, 32, 64, 128, 256, 512, 1024]
let icnsURL = URL(fileURLWithPath: "Resources/AppIcon.icns")
guard let dest = CGImageDestinationCreateWithURL(icnsURL as CFURL, "com.apple.icns" as CFString, sizes.count, nil) else {
    fatalError("Failed to create ICNS destination")
}

for px in sizes {
    if let img = renderIconCGImage(pixelSize: px) {
        CGImageDestinationAddImage(dest, img, nil)
        if px == 1024 {
            let rep = NSBitmapImageRep(cgImage: img)
            if let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: "Resources/AppIconPreview.png"))
            }
        }
    }
}

guard CGImageDestinationFinalize(dest) else {
    fatalError("Failed to finalize AppIcon.icns")
}
print("Successfully wrote white-platter Resources/AppIcon.icns")
