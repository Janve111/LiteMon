import Cocoa
import CoreGraphics

let W: CGFloat = 1500.0
let H: CGFloat = 2000.0
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

// Load our real 1024x1024 ceramic-white AppIcon!
let appIconImage = NSImage(contentsOfFile: "Resources/AppIconPreview.png")

// MARK: - Typography & Drawing Helpers (Flipped Top-Down Coordinates: y=0 at Top, y=2000 at Bottom)

func pFont(_ size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
    if let pf = NSFont(name: weightName(weight), size: size) {
        return pf
    }
    return NSFont.systemFont(ofSize: size, weight: weight)
}

func weightName(_ w: NSFont.Weight) -> String {
    if w.rawValue >= NSFont.Weight.semibold.rawValue { return "PingFangSC-Semibold" }
    if w.rawValue >= NSFont.Weight.medium.rawValue { return "PingFangSC-Medium" }
    return "PingFangSC-Regular"
}

func mFont(_ size: CGFloat, weight: NSFont.Weight = .bold) -> NSFont {
    return NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
}

func cgPath(from bp: NSBezierPath) -> CGPath {
    let path = CGMutablePath()
    var pts = [NSPoint](repeating: .zero, count: 3)
    for i in 0..<bp.elementCount {
        switch bp.element(at: i, associatedPoints: &pts) {
        case .moveTo: path.move(to: pts[0])
        case .lineTo: path.addLine(to: pts[0])
        case .curveTo, .cubicCurveTo: path.addCurve(to: pts[2], control1: pts[0], control2: pts[1])
        case .quadraticCurveTo: path.addQuadCurve(to: pts[1], control: pts[0])
        case .closePath: path.closeSubpath()
        @unknown default: break
        }
    }
    return path
}

final class FlippedPosterCanvas: NSView {
    override var isFlipped: Bool { true }
    var drawBlock: ((CGContext) -> Void)?

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        drawBlock?(ctx)
    }
}

func renderSlide(filename: String, drawBlock: @escaping (CGContext) -> Void) {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(W),
        pixelsHigh: Int(H),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .calibratedRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { fatalError("Failed bitmap rep") }

    let canvas = FlippedPosterCanvas(frame: NSRect(x: 0, y: 0, width: W, height: H))
    canvas.drawBlock = drawBlock

    NSGraphicsContext.saveGraphicsState()
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = nsCtx
    canvas.displayIgnoringOpacity(canvas.bounds, in: nsCtx)
    NSGraphicsContext.restoreGraphicsState()

    if let png = rep.representation(using: .png, properties: [:]) {
        try! png.write(to: URL(fileURLWithPath: filename))
        print("Saved \(filename)")
    }
}

// MARK: - Shared Apple Aesthetic Visual Components

let cInk       = NSColor(srgbRed: 0.08, green: 0.10, blue: 0.14, alpha: 1.0)
let cSub       = NSColor(srgbRed: 0.36, green: 0.40, blue: 0.47, alpha: 1.0)
let cMuted     = NSColor(srgbRed: 0.54, green: 0.58, blue: 0.65, alpha: 1.0)
let cBlue      = NSColor(srgbRed: 0.00, green: 0.48, blue: 1.00, alpha: 1.0)
let cCyan      = NSColor(srgbRed: 0.12, green: 0.72, blue: 0.96, alpha: 1.0)
let cGreen     = NSColor(srgbRed: 0.16, green: 0.78, blue: 0.36, alpha: 1.0)
let cOrange    = NSColor(srgbRed: 1.00, green: 0.58, blue: 0.00, alpha: 1.0)
let cRed       = NSColor(srgbRed: 1.00, green: 0.27, blue: 0.25, alpha: 1.0)

func drawAmbientBackground(_ ctx: CGContext, accentTopRight: NSColor = cBlue, accentBottomLeft: NSColor = cGreen) {
    // Crisp Apple Keynote pearl-white canvas
    let bgCols = [
        NSColor(srgbRed: 0.975, green: 0.982, blue: 0.995, alpha: 1.0).cgColor,
        NSColor(srgbRed: 0.940, green: 0.955, blue: 0.980, alpha: 1.0).cgColor
    ] as CFArray
    let grad = CGGradient(colorsSpace: colorSpace, colors: bgCols, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: W * 0.5, y: 0), end: CGPoint(x: W * 0.5, y: H), options: [])

    // Soft ambient radial mesh blobs
    let blob1 = [
        accentTopRight.withAlphaComponent(0.11).cgColor,
        accentTopRight.withAlphaComponent(0.0).cgColor
    ] as CFArray
    let g1 = CGGradient(colorsSpace: colorSpace, colors: blob1, locations: [0, 1])!
    ctx.drawRadialGradient(g1, startCenter: CGPoint(x: W - 180, y: 220), startRadius: 0, endCenter: CGPoint(x: W - 180, y: 220), endRadius: 760, options: [.drawsBeforeStartLocation])

    let blob2 = [
        accentBottomLeft.withAlphaComponent(0.09).cgColor,
        accentBottomLeft.withAlphaComponent(0.0).cgColor
    ] as CFArray
    let g2 = CGGradient(colorsSpace: colorSpace, colors: blob2, locations: [0, 1])!
    ctx.drawRadialGradient(g2, startCenter: CGPoint(x: 180, y: H - 260), startRadius: 0, endCenter: CGPoint(x: 180, y: H - 260), endRadius: 720, options: [.drawsBeforeStartLocation])
}

func drawWhiteCard(_ ctx: CGContext, rect: NSRect, radius: CGFloat = 34.0, alpha: CGFloat = 0.92, shadowAlpha: CGFloat = 0.08) {
    let bp = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 16), blur: 40, color: NSColor(srgbRed: 0.05, green: 0.10, blue: 0.22, alpha: shadowAlpha).cgColor)
    NSColor(srgbRed: 1, green: 1, blue: 1, alpha: alpha).setFill()
    bp.fill()
    ctx.restoreGState()

    bp.lineWidth = 2.0
    NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.95).setStroke()
    bp.stroke()

    let outer = NSBezierPath(roundedRect: rect.insetBy(dx: -0.5, dy: -0.5), xRadius: radius, yRadius: radius)
    outer.lineWidth = 1.5
    NSColor(srgbRed: 0.08, green: 0.14, blue: 0.25, alpha: 0.06).setStroke()
    outer.stroke()
}

func drawPillBadge(text: String, x: CGFloat, y: CGFloat, bg: NSColor, fg: NSColor, fontSize: CGFloat = 24.0, padX: CGFloat = 26.0, padY: CGFloat = 11.0) -> CGFloat {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: pFont(fontSize, weight: .semibold),
        .foregroundColor: fg
    ]
    let sz = (text as NSString).size(withAttributes: attrs)
    let rect = NSRect(x: x, y: y, width: sz.width + padX * 2, height: sz.height + padY * 2)
    let bp = NSBezierPath(roundedRect: rect, xRadius: rect.height * 0.5, yRadius: rect.height * 0.5)
    bg.setFill()
    bp.fill()
    (text as NSString).draw(at: NSPoint(x: x + padX, y: y + padY), withAttributes: attrs)
    return rect.width
}

func drawFooter(page: String) {
    let leftAttrs: [NSAttributedString.Key: Any] = [
        .font: pFont(24, weight: .medium),
        .foregroundColor: cMuted
    ]
    ("LiteMon · Open Source on GitHub (Janve111/LiteMon)" as NSString).draw(at: NSPoint(x: 96, y: H - 88), withAttributes: leftAttrs)

    let rightAttrs: [NSAttributedString.Key: Any] = [
        .font: mFont(24, weight: .bold),
        .foregroundColor: cMuted
    ]
    let sz = (page as NSString).size(withAttributes: rightAttrs)
    (page as NSString).draw(at: NSPoint(x: W - 96 - sz.width, y: H - 88), withAttributes: rightAttrs)
}

// Helper for drawing a hollow ring gauge in flipped coordinates (12 o'clock = -90 deg, clockwise = increasing angle!)
func drawFlippedRing(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, radius: CGFloat, lineW: CGFloat, ratio: CGFloat, trackCol: NSColor, strokeCol: NSColor) {
    ctx.saveGState()
    ctx.setStrokeColor(trackCol.cgColor)
    ctx.setLineWidth(lineW)
    ctx.addArc(center: CGPoint(x: cx, y: cy), radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()

    if ratio > 0.01 {
        let startA = -CGFloat.pi * 0.5
        let endA = startA + (.pi * 2.0 * min(0.998, ratio))
        ctx.setStrokeColor(strokeCol.cgColor)
        ctx.setLineWidth(lineW)
        ctx.setLineCap(.round)
        ctx.addArc(center: CGPoint(x: cx, y: cy), radius: radius, startAngle: startA, endAngle: endA, clockwise: false)
        ctx.strokePath()
    }
    ctx.restoreGState()
}

func drawFlippedBar(rect: NSRect, ratio: CGFloat, trackCol: NSColor, fillCol: NSColor, radius: CGFloat) {
    let track = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    trackCol.setFill()
    track.fill()

    if ratio > 0.01 {
        let fh = max(radius * 1.5, rect.height * ratio)
        NSGraphicsContext.current?.saveGraphicsState()
        track.addClip()
        fillCol.setFill()
        // In flipped coords, bottom of bar is rect.maxY - fh!
        NSRect(x: rect.minX, y: rect.maxY - fh, width: rect.width, height: fh).fill()
        NSGraphicsContext.current?.restoreGraphicsState()
    }
}

// Draws a scaled-up authentic LiteMon Ring+2Row or Bar+2Row metric group inside a mocked menu bar
func drawMockStatusMetric(_ ctx: CGContext, mode: String, x: CGFloat, cy: CGFloat, title: String, value: String, ratio: CGFloat, color: NSColor, isDarkBar: Bool, scale: CGFloat = 2.4) -> CGFloat {
    let fg = isDarkBar ? NSColor.white : cInk
    let subFg = fg.withAlphaComponent(0.78)
    let track = fg.withAlphaComponent(0.24)

    let topAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 8.8 * scale, weight: .bold),
        .foregroundColor: subFg
    ]
    let botAttrs: [NSAttributedString.Key: Any] = [
        .font: mFont(10.8 * scale, weight: .bold),
        .foregroundColor: fg
    ]
    let tw = (title as NSString).size(withAttributes: topAttrs).width
    let bw = (value as NSString).size(withAttributes: botAttrs).width

    var textX = x
    if mode == "ring" {
        let rSize = 17.0 * scale
        drawFlippedRing(ctx, cx: x + rSize * 0.5, cy: cy, radius: 7.0 * scale, lineW: 2.5 * scale, ratio: ratio, trackCol: track, strokeCol: color)
        textX = x + rSize + 3.5 * scale
    } else {
        let barW = 7.5 * scale
        let barH = 18.5 * scale
        drawFlippedBar(rect: NSRect(x: x, y: cy - barH * 0.5, width: barW, height: barH), ratio: ratio, trackCol: track, fillCol: color, radius: 2.2 * scale)
        textX = x + barW + 3.5 * scale
    }

    (title as NSString).draw(at: NSPoint(x: textX, y: cy - 11.2 * scale), withAttributes: topAttrs)
    (value as NSString).draw(at: NSPoint(x: textX, y: cy - 0.8 * scale), withAttributes: botAttrs)

    return (textX - x) + max(tw, bw) + 8.5 * scale
}

// ============================================================================
// SLIDE 1: HERO COVER
// ============================================================================
func makeSlide1() {
    renderSlide(filename: "Promo/01_Cover.png") { ctx in
        drawAmbientBackground(ctx, accentTopRight: cBlue, accentBottomLeft: cCyan)

        // Top tag
        _ = drawPillBadge(
            text: "Apple Silicon 原生开源工具 · 免 Sudo 权限",
            x: 96, y: 112,
            bg: cBlue.withAlphaComponent(0.11),
            fg: cBlue,
            fontSize: 25
        )

        // Hero Title
        let heroBlueAttrs: [NSAttributedString.Key: Any] = [
            .font: pFont(96, weight: .semibold),
            .foregroundColor: cBlue
        ]
        let heroInkAttrs: [NSAttributedString.Key: Any] = [
            .font: pFont(88, weight: .semibold),
            .foregroundColor: cInk
        ]
        ("仅 171 KB" as NSString).draw(at: NSPoint(x: 96, y: 196), withAttributes: heroBlueAttrs)
        ("Mac 极简状态栏监控" as NSString).draw(at: NSPoint(x: 96, y: 318), withAttributes: heroInkAttrs)

        let subAttrs: [NSAttributedString.Key: Any] = [
            .font: pFont(34, weight: .regular),
            .foregroundColor: cSub
        ]
        ("监控软件不该比被监控软件还吃内存 — 纯 C 与原生 AppKit 打造" as NSString).draw(at: NSPoint(x: 96, y: 446), withAttributes: subAttrs)

        // Center Showcase MacBook Screen Top Frame + Wallpaper + Notch + Live Menu Bar!
        let screenRect = NSRect(x: 96, y: 550, width: W - 192, height: 690)
        let screenOuter = NSBezierPath(roundedRect: screenRect, xRadius: 42, yRadius: 42)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 24), blur: 55, color: NSColor(srgbRed: 0.04, green: 0.08, blue: 0.18, alpha: 0.18).cgColor)
        NSColor(srgbRed: 0.09, green: 0.10, blue: 0.14, alpha: 1.0).setFill()
        screenOuter.fill()
        ctx.restoreGState()

        // Inner Bezel
        let displayRect = screenRect.insetBy(dx: 18, dy: 18)
        let displayPath = NSBezierPath(roundedRect: displayRect, xRadius: 30, yRadius: 30)
        ctx.saveGState()
        displayPath.addClip()

        // Rich macOS Sequoia Deep Blue-Teal Wallpaper inside Laptop Screen
        let wpCols = [
            NSColor(srgbRed: 0.07, green: 0.22, blue: 0.44, alpha: 1.0).cgColor,
            NSColor(srgbRed: 0.12, green: 0.46, blue: 0.68, alpha: 1.0).cgColor,
            NSColor(srgbRed: 0.16, green: 0.25, blue: 0.42, alpha: 1.0).cgColor
        ] as CFArray
        let wpGrad = CGGradient(colorsSpace: colorSpace, colors: wpCols, locations: [0.0, 0.55, 1.0])!
        ctx.drawLinearGradient(wpGrad, start: CGPoint(x: displayRect.minX, y: displayRect.minY), end: CGPoint(x: displayRect.maxX, y: displayRect.maxY), options: [])

        // Frosted Dark Translucent Menu Bar at Top of Screen (height = 78)
        let mbRect = NSRect(x: displayRect.minX, y: displayRect.minY, width: displayRect.width, height: 78)
        NSColor(srgbRed: 0.06, green: 0.10, blue: 0.18, alpha: 0.58).setFill()
        mbRect.fill()

        // MacBook Pro Camera Notch on the Left-Center
        let notchRect = NSRect(x: displayRect.minX + 60, y: displayRect.minY - 10, width: 220, height: 74)
        let notchPath = NSBezierPath(roundedRect: notchRect, xRadius: 18, yRadius: 18)
        NSColor(srgbRed: 0.04, green: 0.05, blue: 0.07, alpha: 1.0).setFill()
        notchPath.fill()
        // Tiny camera lens dot
        let camDot = NSBezierPath(ovalIn: NSRect(x: notchRect.midX - 7, y: displayRect.minY + 24, width: 14, height: 14))
        NSColor(srgbRed: 0.12, green: 0.18, blue: 0.30, alpha: 1.0).setFill()
        camDot.fill()

        // Draw Live LiteMon Ring Widgets inside the Menu Bar!
        var mx = notchRect.maxX + 54
        let mcy = mbRect.midY + 1
        mx += drawMockStatusMetric(ctx, mode: "ring", x: mx, cy: mcy, title: "CPU", value: "14%", ratio: 0.14, color: cGreen, isDarkBar: true, scale: 2.35)
        mx += drawMockStatusMetric(ctx, mode: "ring", x: mx, cy: mcy, title: "GPU", value: "11%", ratio: 0.11, color: cGreen, isDarkBar: true, scale: 2.35)
        mx += drawMockStatusMetric(ctx, mode: "ring", x: mx, cy: mcy, title: "RAM", value: "64%", ratio: 0.64, color: cBlue, isDarkBar: true, scale: 2.35)
        _  =  drawMockStatusMetric(ctx, mode: "ring", x: mx, cy: mcy, title: "TMP", value: "36°", ratio: 0.25, color: cGreen, isDarkBar: true, scale: 2.35)

        // System clock on far right
        let clkAttrs: [NSAttributedString.Key: Any] = [
            .font: pFont(25, weight: .semibold),
            .foregroundColor: NSColor.white.withAlphaComponent(0.92)
        ]
        ("15:42" as NSString).draw(at: NSPoint(x: displayRect.maxX - 104, y: mbRect.midY - 17), withAttributes: clkAttrs)

        // Center Floating App Icon + Brand Lockup inside the Display!
        if let icon = appIconImage {
            let iconRect = NSRect(x: displayRect.midX - 150, y: displayRect.minY + 135, width: 300, height: 300)
            icon.draw(in: iconRect)
        }
        let appNameAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 54, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        let nameStr = "LiteMon"
        let nSz = (nameStr as NSString).size(withAttributes: appNameAttrs)
        (nameStr as NSString).draw(at: NSPoint(x: displayRect.midX - nSz.width * 0.5, y: displayRect.minY + 445), withAttributes: appNameAttrs)

        let tagStr = "CPU  ·  GPU  ·  RAM 应用排行  ·  ROM  ·  芯片温度"
        let tagAttrs: [NSAttributedString.Key: Any] = [
            .font: pFont(27, weight: .medium),
            .foregroundColor: NSColor.white.withAlphaComponent(0.86)
        ]
        let tSz = (tagStr as NSString).size(withAttributes: tagAttrs)
        (tagStr as NSString).draw(at: NSPoint(x: displayRect.midX - tSz.width * 0.5, y: displayRect.minY + 528), withAttributes: tagAttrs)

        ctx.restoreGState() // end display clip

        // Bottom 3 Highlight Bento Mini-Cards
        let cardY: CGFloat = 1310
        let cardH: CGFloat = 250
        let gap: CGFloat = 32
        let cardW: CGFloat = (W - 192 - gap * 2) / 3.0

        let highlights: [(String, String, String, NSColor)] = [
            ("171 KB", "超微主程序", "零 SwiftUI / Electron 臃肿依赖", cBlue),
            ("~14 MB", "极低内存常驻", "句柄启动缓存 · 收起零多余重绘", cGreen),
            ("0.0%",   "息屏休眠功耗", "合盖或显示器休眠自动暂停轮询", cBlue)
        ]

        for (i, hItem) in highlights.enumerated() {
            let rx = 96 + CGFloat(i) * (cardW + gap)
            let r = NSRect(x: rx, y: cardY, width: cardW, height: cardH)
            drawWhiteCard(ctx, rect: r, radius: 30)

            let numAttrs: [NSAttributedString.Key: Any] = [
                .font: mFont(58, weight: .bold),
                .foregroundColor: hItem.3
            ]
            (hItem.0 as NSString).draw(at: NSPoint(x: rx + 34, y: cardY + 34), withAttributes: numAttrs)

            let tAttrs: [NSAttributedString.Key: Any] = [
                .font: pFont(30, weight: .semibold),
                .foregroundColor: cInk
            ]
            (hItem.1 as NSString).draw(at: NSPoint(x: rx + 34, y: cardY + 118), withAttributes: tAttrs)

            let dAttrs: [NSAttributedString.Key: Any] = [
                .font: pFont(21, weight: .regular),
                .foregroundColor: cSub
            ]
            (hItem.2 as NSString).draw(at: NSPoint(x: rx + 34, y: cardY + 172), withAttributes: dAttrs)
        }

        // Bottom Wide Pill Banner
        let bannerRect = NSRect(x: 96, y: 1620, width: W - 192, height: 196)
        drawWhiteCard(ctx, rect: bannerRect, radius: 30)
        let bTitle: [NSAttributedString.Key: Any] = [.font: pFont(32, weight: .semibold), .foregroundColor: cInk]
        let bSub: [NSAttributedString.Key: Any]   = [.font: pFont(25, weight: .regular), .foregroundColor: cSub]
        ("专为 M1 / M2 / M3 / M4 系列 Mac 量身定制" as NSString).draw(at: NSPoint(x: 138, y: 1662), withAttributes: bTitle)
        ("无需输入管理员密码，开箱直读芯片核心温度与统一内存物理占用" as NSString).draw(at: NSPoint(x: 138, y: 1722), withAttributes: bSub)

        drawFooter(page: "01 / 04")
    }
}

// ============================================================================
// SLIDE 2: STATUS BAR CUSTOMIZATION & NOTCH SAFETY
// ============================================================================
func makeSlide2() {
    renderSlide(filename: "Promo/02_MenuBar_Styles.png") { ctx in
        drawAmbientBackground(ctx, accentTopRight: cCyan, accentBottomLeft: cBlue)

        _ = drawPillBadge(text: "02 · 状态栏百变形态", x: 96, y: 112, bg: cBlue.withAlphaComponent(0.11), fg: cBlue, fontSize: 25)

        let titleAttrs: [NSAttributedString.Key: Any] = [.font: pFont(76, weight: .semibold), .foregroundColor: cInk]
        ("三种图形自由切换" as NSString).draw(at: NSPoint(x: 96, y: 198), withAttributes: titleAttrs)
        ("再也不怕「刘海」吞图标" as NSString).draw(at: NSPoint(x: 96, y: 298), withAttributes: titleAttrs)

        let subAttrs: [NSAttributedString.Key: Any] = [.font: pFont(31, weight: .regular), .foregroundColor: cSub]
        ("5 大硬件指标任意勾选组合 · 图文并茂 · 支持彩色负载或系统原生单色" as NSString).draw(at: NSPoint(x: 96, y: 416), withAttributes: subAttrs)

        // Card 1: Ring Gauge Style (Dark Menu Bar Strip)
        let c1 = NSRect(x: 96, y: 520, width: W - 192, height: 370)
        drawWhiteCard(ctx, rect: c1, radius: 34)
        _ = drawPillBadge(text: "样式 A · 圆环仪表 + 双排数值", x: 136, y: 560, bg: cBlue.withAlphaComponent(0.12), fg: cBlue, fontSize: 24)
        ("中空环形进度槽搭配右侧上下双排数值，清爽通透" as NSString).draw(
            at: NSPoint(x: 136, y: 632),
            withAttributes: [.font: pFont(25, weight: .regular), .foregroundColor: cSub]
        )

        let bar1 = NSRect(x: 136, y: 706, width: W - 272, height: 136)
        let bar1Path = NSBezierPath(roundedRect: bar1, xRadius: 24, yRadius: 24)
        NSColor(srgbRed: 0.11, green: 0.14, blue: 0.20, alpha: 1.0).setFill()
        bar1Path.fill()

        var x1: CGFloat = 196
        let cy1 = bar1.midY + 2
        x1 += drawMockStatusMetric(ctx, mode: "ring", x: x1, cy: cy1, title: "CPU", value: "18%", ratio: 0.18, color: cGreen, isDarkBar: true, scale: 3.1)
        x1 += drawMockStatusMetric(ctx, mode: "ring", x: x1, cy: cy1, title: "GPU", value: "24%", ratio: 0.24, color: cGreen, isDarkBar: true, scale: 3.1)
        x1 += drawMockStatusMetric(ctx, mode: "ring", x: x1, cy: cy1, title: "RAM", value: "68%", ratio: 0.68, color: cOrange, isDarkBar: true, scale: 3.1)
        _  =  drawMockStatusMetric(ctx, mode: "ring", x: x1, cy: cy1, title: "TMP", value: "37°", ratio: 0.28, color: cGreen, isDarkBar: true, scale: 3.1)

        // Card 2: Vertical Capsule Bar Style (Light Menu Bar Strip)
        let c2 = NSRect(x: 96, y: 930, width: W - 192, height: 370)
        drawWhiteCard(ctx, rect: c2, radius: 34)
        _ = drawPillBadge(text: "样式 B · 竖向胶囊柱状图", x: 136, y: 970, bg: cGreen.withAlphaComponent(0.14), fg: NSColor(srgbRed: 0.08, green: 0.60, blue: 0.24, alpha: 1), fontSize: 24)
        ("高对比度竖向液位柱，支持深浅壁纸自适应单色与绿/橙/红负载变色" as NSString).draw(
            at: NSPoint(x: 136, y: 1042),
            withAttributes: [.font: pFont(25, weight: .regular), .foregroundColor: cSub]
        )

        let bar2 = NSRect(x: 136, y: 1116, width: W - 272, height: 136)
        let bar2Path = NSBezierPath(roundedRect: bar2, xRadius: 24, yRadius: 24)
        NSColor(srgbRed: 0.92, green: 0.94, blue: 0.97, alpha: 1.0).setFill()
        bar2Path.fill()

        var x2: CGFloat = 196
        let cy2 = bar2.midY + 2
        x2 += drawMockStatusMetric(ctx, mode: "bar", x: x2, cy: cy2, title: "CPU", value: "12%", ratio: 0.12, color: cGreen, isDarkBar: false, scale: 3.1)
        x2 += drawMockStatusMetric(ctx, mode: "bar", x: x2, cy: cy2, title: "RAM", value: "66%", ratio: 0.66, color: cOrange, isDarkBar: false, scale: 3.1)
        x2 += drawMockStatusMetric(ctx, mode: "bar", x: x2, cy: cy2, title: "ROM", value: "42%", ratio: 0.42, color: cGreen, isDarkBar: false, scale: 3.1)
        _  =  drawMockStatusMetric(ctx, mode: "bar", x: x2, cy: cy2, title: "TMP", value: "35°", ratio: 0.25, color: cGreen, isDarkBar: false, scale: 3.1)

        // Card 3: Smart Notch-Safe 2-Row Compact Fallback
        let c3 = NSRect(x: 96, y: 1340, width: W - 192, height: 470)
        drawWhiteCard(ctx, rect: c3, radius: 34)
        _ = drawPillBadge(text: "智能防刘海遮挡 · 双排紧凑模式", x: 136, y: 1380, bg: cOrange.withAlphaComponent(0.14), fg: NSColor(srgbRed: 0.85, green: 0.44, blue: 0.0, alpha: 1), fontSize: 24)
        ("当 14 / 16 寸 MacBook 菜单栏图标过多触碰摄像头刘海时，自动切换为双排紧凑图文网格：" as NSString).draw(
            at: NSPoint(x: 136, y: 1452),
            withAttributes: [.font: pFont(25, weight: .regular), .foregroundColor: cSub]
        )

        let bar3 = NSRect(x: 136, y: 1524, width: W - 272, height: 146)
        let bar3Path = NSBezierPath(roundedRect: bar3, xRadius: 24, yRadius: 24)
        NSColor(srgbRed: 0.14, green: 0.17, blue: 0.23, alpha: 1.0).setFill()
        bar3Path.fill()

        // Draw Notch on left of bar3
        let miniNotch = NSRect(x: bar3.minX + 36, y: bar3.minY, width: 250, height: 108)
        let mnPath = NSBezierPath(roundedRect: miniNotch, xRadius: 20, yRadius: 20)
        NSColor(srgbRed: 0.04, green: 0.05, blue: 0.07, alpha: 1.0).setFill()
        mnPath.fill()
        ("刘海区域" as NSString).draw(
            at: NSPoint(x: miniNotch.midX - 44, y: miniNotch.midY - 14),
            withAttributes: [.font: pFont(22, weight: .medium), .foregroundColor: NSColor.white.withAlphaComponent(0.45)]
        )

        // Draw 2x2 Compact Stacked Graphic+Number Grid right next to notch!
        let gx = miniNotch.maxX + 56
        let compAttrs: [NSAttributedString.Key: Any] = [.font: mFont(30, weight: .bold), .foregroundColor: NSColor.white]
        drawFlippedBar(rect: NSRect(x: gx, y: bar3.minY + 28, width: 14, height: 34), ratio: 0.16, trackCol: .white.withAlphaComponent(0.24), fillCol: cGreen, radius: 4)
        ("C16%" as NSString).draw(at: NSPoint(x: gx + 22, y: bar3.minY + 24), withAttributes: compAttrs)

        drawFlippedBar(rect: NSRect(x: gx, y: bar3.minY + 84, width: 14, height: 34), ratio: 0.11, trackCol: .white.withAlphaComponent(0.24), fillCol: cGreen, radius: 4)
        ("G11%" as NSString).draw(at: NSPoint(x: gx + 22, y: bar3.minY + 80), withAttributes: compAttrs)

        let gx2 = gx + 150
        drawFlippedBar(rect: NSRect(x: gx2, y: bar3.minY + 28, width: 14, height: 34), ratio: 0.64, trackCol: .white.withAlphaComponent(0.24), fillCol: cOrange, radius: 4)
        ("R64%" as NSString).draw(at: NSPoint(x: gx2 + 22, y: bar3.minY + 24), withAttributes: compAttrs)

        drawFlippedBar(rect: NSRect(x: gx2, y: bar3.minY + 84, width: 14, height: 34), ratio: 0.30, trackCol: .white.withAlphaComponent(0.24), fillCol: cGreen, radius: 4)
        ("36°C" as NSString).draw(at: NSPoint(x: gx2 + 22, y: bar3.minY + 80), withAttributes: compAttrs)

        ("← 4 项图文总宽仅约 75pt，空间再窄也稳稳显示！" as NSString).draw(
            at: NSPoint(x: gx2 + 165, y: bar3.midY - 18),
            withAttributes: [.font: pFont(25, weight: .semibold), .foregroundColor: NSColor(srgbRed: 0.40, green: 0.85, blue: 1.0, alpha: 1)]
        )

        // Bottom checkmarks inside card 3
        ("✓ CPU / GPU / RAM / ROM / 温度 五项独立开关     ✓ 纯文字双排模式可选     ✓ 等宽字体数字不跳动" as NSString).draw(
            at: NSPoint(x: 136, y: 1716),
            withAttributes: [.font: pFont(24, weight: .medium), .foregroundColor: cInk]
        )

        drawFooter(page: "02 / 04")
    }
}

// ============================================================================
// SLIDE 3: CONTROL CENTER POPOVER & PER-APP RAM RANKING
// ============================================================================
func makeSlide3() {
    renderSlide(filename: "Promo/03_ControlCenter_RAM.png") { ctx in
        drawAmbientBackground(ctx, accentTopRight: cGreen, accentBottomLeft: cBlue)

        _ = drawPillBadge(text: "03 · 控制中心面板 & 内存排行", x: 96, y: 112, bg: cGreen.withAlphaComponent(0.14), fg: NSColor(srgbRed: 0.08, green: 0.60, blue: 0.24, alpha: 1), fontSize: 25)

        let titleAttrs: [NSAttributedString.Key: Any] = [.font: pFont(76, weight: .semibold), .foregroundColor: cInk]
        ("谁在偷偷吃内存？" as NSString).draw(at: NSPoint(x: 96, y: 198), withAttributes: titleAttrs)
        ("点开面板一眼抓出来" as NSString).draw(at: NSPoint(x: 96, y: 298), withAttributes: titleAttrs)

        let subAttrs: [NSAttributedString.Key: Any] = [.font: pFont(30, weight: .regular), .foregroundColor: cSub]
        ("活动监视器同源物理内存算法 · 自动合并多进程软件 · 改设置面板常驻不闪退" as NSString).draw(at: NSPoint(x: 96, y: 414), withAttributes: subAttrs)

        // Draw Authentic High-Resolution Popover Mockup on Left-Center + Callout Annotations on Right!
        let popW: CGFloat = 780
        let popH: CGFloat = 1320
        let popX: CGFloat = 96
        let popY: CGFloat = 508
        let popRect = NSRect(x: popX, y: popY, width: popW, height: popH)
        drawWhiteCard(ctx, rect: popRect, radius: 38, alpha: 0.97, shadowAlpha: 0.13)

        // Popover Header
        if let icon = appIconImage {
            icon.draw(in: NSRect(x: popX + 32, y: popY + 22, width: 46, height: 46))
        }
        ("LiteMon 性能监控" as NSString).draw(
            at: NSPoint(x: popX + 90, y: popY + 26),
            withAttributes: [.font: pFont(28, weight: .semibold), .foregroundColor: cInk]
        )
        ("活动监视器 ↗" as NSString).draw(
            at: NSPoint(x: popX + popW - 196, y: popY + 29),
            withAttributes: [.font: pFont(24, weight: .medium), .foregroundColor: cMuted]
        )

        func drawPopSep(_ y: CGFloat, inset: CGFloat = 30) {
            let p = NSBezierPath()
            p.move(to: NSPoint(x: popX + inset, y: y))
            p.line(to: NSPoint(x: popX + popW - inset, y: y))
            p.lineWidth = 1.5
            NSColor(srgbRed: 0.1, green: 0.14, blue: 0.2, alpha: 0.08).setStroke()
            p.stroke()
        }
        drawPopSep(popY + 84, inset: 0)

        func drawPopMetricRow(y: CGFloat, title: String, hint: String?, val: String, sub: String, ratio: CGFloat, col: NSColor) {
            let tA: [NSAttributedString.Key: Any] = [.font: pFont(27, weight: .semibold), .foregroundColor: cInk]
            let tSz = (title as NSString).size(withAttributes: tA)
            (title as NSString).draw(at: NSPoint(x: popX + 34, y: y + 14), withAttributes: tA)

            if let h = hint {
                (h as NSString).draw(
                    at: NSPoint(x: popX + 34 + tSz.width + 16, y: y + 18),
                    withAttributes: [.font: pFont(23, weight: .medium), .foregroundColor: cBlue]
                )
            }

            let vA: [NSAttributedString.Key: Any] = [.font: mFont(28, weight: .bold), .foregroundColor: col]
            let vSz = (val as NSString).size(withAttributes: vA)
            (val as NSString).draw(at: NSPoint(x: popX + popW - 34 - vSz.width, y: y + 14), withAttributes: vA)

            // 16pt smooth bar
            let bw = popW - 68
            let track = NSBezierPath(roundedRect: NSRect(x: popX + 34, y: y + 60, width: bw, height: 16), xRadius: 8, yRadius: 8)
            NSColor(srgbRed: 0.1, green: 0.15, blue: 0.25, alpha: 0.09).setFill()
            track.fill()

            let fill = NSBezierPath(roundedRect: NSRect(x: popX + 34, y: y + 60, width: max(16, bw * ratio), height: 16), xRadius: 8, yRadius: 8)
            col.setFill()
            fill.fill()

            (sub as NSString).draw(
                at: NSPoint(x: popX + 34, y: y + 86),
                withAttributes: [.font: mFont(22, weight: .regular), .foregroundColor: cSub]
            )
        }

        var ry = popY + 88
        drawPopMetricRow(y: ry, title: "CPU · Apple M1 Pro", hint: nil, val: "14.2%", sub: "用户 9.1% · 系统 5.1% · 10核 (8P+2E)", ratio: 0.142, col: cBlue)
        ry += 126; drawPopSep(ry)
        drawPopMetricRow(y: ry, title: "GPU · 图形处理器", hint: nil, val: "18%", sub: "渲染 16% · 贴片 12% · 显存 612 MB", ratio: 0.18, col: cBlue)
        ry += 126; drawPopSep(ry)
        drawPopMetricRow(y: ry, title: "RAM · 统一内存", hint: "▾ 应用排行", val: "10.4 / 16 GB (65%)", sub: "应用 7.1G · 联动 2.2G · 压缩 1.1G", ratio: 0.65, col: cBlue)
        ry += 126; drawPopSep(ry)

        // Per-App RAM Ranking Rows inside Popover!
        let appRows: [(String, String, String, CGFloat, NSColor, Bool)] = [
            ("Firefox",      "(15)", "2.08 GB", 1.00, NSColor(srgbRed: 1.0, green: 0.45, blue: 0.1, alpha: 1), false),
            ("Xcode",        "(8)",  "1.75 GB", 0.84, cBlue, false),
            ("WeChat",       "(4)",  "486 MB",  0.24, cGreen, false),
            ("SakuraCat",    "",     "220 MB",  0.12, NSColor(srgbRed: 0.55, green: 0.35, blue: 0.92, alpha: 1), false),
            ("LiteMon (本软件)", "",  "14.2 MB", 0.06, cGreen, true)
        ]

        ry += 10
        for (idx, ar) in appRows.enumerated() {
            let rowRect = NSRect(x: popX + 24, y: ry, width: popW - 48, height: 50)
            if ar.5 {
                let hi = NSBezierPath(roundedRect: rowRect, xRadius: 10, yRadius: 10)
                cGreen.withAlphaComponent(0.14).setFill()
                hi.fill()
            } else if idx % 2 == 1 {
                let zeb = NSBezierPath(roundedRect: rowRect, xRadius: 10, yRadius: 10)
                NSColor(srgbRed: 0.1, green: 0.14, blue: 0.22, alpha: 0.04).setFill()
                zeb.fill()
            }

            // App mini icon badge
            let icRect = NSRect(x: popX + 40, y: ry + 11, width: 28, height: 28)
            if ar.5, let icon = appIconImage {
                icon.draw(in: icRect)
            } else {
                let icP = NSBezierPath(roundedRect: icRect, xRadius: 7, yRadius: 7)
                ar.4.setFill()
                icP.fill()
            }

            let nAttr: [NSAttributedString.Key: Any] = [
                .font: pFont(23, weight: ar.5 ? .semibold : .medium),
                .foregroundColor: ar.5 ? NSColor(srgbRed: 0.06, green: 0.52, blue: 0.20, alpha: 1) : cInk
            ]
            let nSz = (ar.0 as NSString).size(withAttributes: nAttr)
            (ar.0 as NSString).draw(at: NSPoint(x: popX + 80, y: ry + 9), withAttributes: nAttr)

            if !ar.1.isEmpty {
                (ar.1 as NSString).draw(
                    at: NSPoint(x: popX + 80 + nSz.width + 8, y: ry + 12),
                    withAttributes: [.font: mFont(20, weight: .regular), .foregroundColor: cMuted]
                )
            }

            let mAttr: [NSAttributedString.Key: Any] = [
                .font: mFont(23, weight: .bold),
                .foregroundColor: ar.5 ? NSColor(srgbRed: 0.06, green: 0.52, blue: 0.20, alpha: 1) : cInk
            ]
            let mSz = (ar.2 as NSString).size(withAttributes: mAttr)
            let mX = popX + popW - 40 - mSz.width
            (ar.2 as NSString).draw(at: NSPoint(x: mX, y: ry + 10), withAttributes: mAttr)

            // Mini proportional bar
            let mbW: CGFloat = 92
            let mbX = mX - mbW - 20
            let tr = NSBezierPath(roundedRect: NSRect(x: mbX, y: ry + 21, width: mbW, height: 9), xRadius: 4.5, yRadius: 4.5)
            NSColor(srgbRed: 0.1, green: 0.14, blue: 0.2, alpha: 0.10).setFill()
            tr.fill()
            let fl = NSBezierPath(roundedRect: NSRect(x: mbX, y: ry + 21, width: mbW * ar.3, height: 9), xRadius: 4.5, yRadius: 4.5)
            (ar.5 ? cGreen : cBlue).setFill()
            fl.fill()

            ry += 52
        }

        ry += 8; drawPopSep(ry)
        drawPopMetricRow(y: ry, title: "温度 · 硬件传感器", hint: nil, val: "36.8°C", sub: "峰值 38° · GPU 37° · SSD 31° · 电池 30°", ratio: 0.22, col: cGreen)
        ry += 126; drawPopSep(ry)

        // Bottom Blue Pill Controls & Green Slide Switches Preview inside Popover!
        ry += 18
        let pills = [("CPU", true), ("GPU", true), ("RAM", true), ("ROM", false), ("温度", true)]
        let pw: CGFloat = 128
        for (i, pl) in pills.enumerated() {
            let px = popX + 34 + CGFloat(i) * (pw + 18)
            let pr = NSRect(x: px, y: ry, width: pw, height: 48)
            let pbp = NSBezierPath(roundedRect: pr, xRadius: 12, yRadius: 12)
            (pl.1 ? cBlue : NSColor(srgbRed: 0.1, green: 0.14, blue: 0.2, alpha: 0.08)).setFill()
            pbp.fill()
            let pa: [NSAttributedString.Key: Any] = [.font: pFont(22, weight: .semibold), .foregroundColor: pl.1 ? .white : cInk]
            let psz = (pl.0 as NSString).size(withAttributes: pa)
            (pl.0 as NSString).draw(at: NSPoint(x: px + (pw - psz.width) * 0.5, y: ry + 8), withAttributes: pa)
        }

        ry += 68
        // Segmented blue slider 1: Mode
        let segR = NSRect(x: popX + 34, y: ry, width: popW - 68, height: 48)
        NSColor(srgbRed: 0.1, green: 0.14, blue: 0.2, alpha: 0.08).setFill()
        NSBezierPath(roundedRect: segR, xRadius: 13, yRadius: 13).fill()
        let segW = segR.width / 3.0
        let actSeg = NSRect(x: segR.minX + segW + 4, y: ry + 4, width: segW - 8, height: 40)
        cBlue.setFill()
        NSBezierPath(roundedRect: actSeg, xRadius: 10, yRadius: 10).fill()
        for (i, sLbl) in ["柱形图", "圆环图", "纯文字"].enumerated() {
            let sa: [NSAttributedString.Key: Any] = [.font: pFont(22, weight: .semibold), .foregroundColor: i == 1 ? .white : cInk]
            let ssz = (sLbl as NSString).size(withAttributes: sa)
            (sLbl as NSString).draw(at: NSPoint(x: segR.minX + CGFloat(i) * segW + (segW - ssz.width) * 0.5, y: ry + 8), withAttributes: sa)
        }

        ry += 62
        // Segmented blue slider 2: Layout
        let segR2 = NSRect(x: popX + 34, y: ry, width: popW - 68, height: 48)
        NSColor(srgbRed: 0.1, green: 0.14, blue: 0.2, alpha: 0.08).setFill()
        NSBezierPath(roundedRect: segR2, xRadius: 13, yRadius: 13).fill()
        let segW2 = segR2.width / 2.0
        let actSeg2 = NSRect(x: segR2.minX + 4, y: ry + 4, width: segW2 - 8, height: 40)
        cBlue.setFill()
        NSBezierPath(roundedRect: actSeg2, xRadius: 10, yRadius: 10).fill()
        for (i, sLbl) in ["单排大尺寸", "双排紧凑 (防刘海)"].enumerated() {
            let sa: [NSAttributedString.Key: Any] = [.font: pFont(21, weight: .semibold), .foregroundColor: i == 0 ? .white : cInk]
            let ssz = (sLbl as NSString).size(withAttributes: sa)
            (sLbl as NSString).draw(at: NSPoint(x: segR2.minX + CGFloat(i) * segW2 + (segW2 - ssz.width) * 0.5, y: ry + 9), withAttributes: sa)
        }

        ry += 64
        // Two Apple Green Slide Switches!
        func drawGreenSwitch(x: CGFloat, y: CGFloat, label: String) {
            let sw = NSRect(x: x, y: y, width: 62, height: 34)
            cGreen.setFill()
            NSBezierPath(roundedRect: sw, xRadius: 17, yRadius: 17).fill()
            NSColor.white.setFill()
            NSBezierPath(ovalIn: NSRect(x: x + 31, y: y + 3.5, width: 27, height: 27)).fill()
            (label as NSString).draw(at: NSPoint(x: x + 76, y: y + 1), withAttributes: [.font: pFont(22, weight: .medium), .foregroundColor: cInk])
        }
        drawGreenSwitch(x: popX + 34, y: ry, label: "显示百分比数值")
        drawGreenSwitch(x: popX + 398, y: ry, label: "彩色负载变色")

        ry += 54
        drawPopSep(ry)
        ry += 18
        // Bottom Popover Footer: Refresh Rate + Launch at Login + Quit
        ("刷新" as NSString).draw(at: NSPoint(x: popX + 34, y: ry + 6), withAttributes: [.font: pFont(21, weight: .regular), .foregroundColor: cSub])
        let rateR = NSRect(x: popX + 90, y: ry, width: 228, height: 42)
        NSColor(srgbRed: 0.1, green: 0.14, blue: 0.2, alpha: 0.08).setFill()
        NSBezierPath(roundedRect: rateR, xRadius: 11, yRadius: 11).fill()
        let rw3 = rateR.width / 3.0
        cBlue.setFill()
        NSBezierPath(roundedRect: NSRect(x: rateR.minX + rw3 + 3, y: ry + 3, width: rw3 - 6, height: 36), xRadius: 8, yRadius: 8).fill()
        for (i, rl) in ["1秒", "2秒", "5秒"].enumerated() {
            let ra: [NSAttributedString.Key: Any] = [.font: pFont(20, weight: .semibold), .foregroundColor: i == 1 ? .white : cInk]
            let rsz = (rl as NSString).size(withAttributes: ra)
            (rl as NSString).draw(at: NSPoint(x: rateR.minX + CGFloat(i) * rw3 + (rw3 - rsz.width) * 0.5, y: ry + 7), withAttributes: ra)
        }
        drawGreenSwitch(x: popX + 350, y: ry + 4, label: "开机自启")

        let quitR = NSRect(x: popX + popW - 134, y: ry, width: 100, height: 42)
        NSColor(srgbRed: 0.1, green: 0.14, blue: 0.2, alpha: 0.08).setFill()
        NSBezierPath(roundedRect: quitR, xRadius: 11, yRadius: 11).fill()
        ("退出" as NSString).draw(at: NSPoint(x: quitR.midX - 21, y: ry + 6), withAttributes: [.font: pFont(21, weight: .medium), .foregroundColor: cInk])

        // Right Column: 3 Feature Callout Cards!
        let rx: CGFloat = popX + popW + 36
        let rw: CGFloat = W - 96 - rx

        let callouts: [(String, String, String, NSColor, CGFloat)] = [
            ("子进程自动合并", "浏览器与 IDE 动辄十几个渲染子进程，自动归并到同一应用名下统计真实物理内存。", "精准抓出内存大户", cBlue, 550),
            ("自身仅占 ~14 MB", "弹窗收起时完全停止进程遍历与视图重绘，常驻内存不到同类软件的 1/10。", "轻量不添乱", cGreen, 960),
            ("驻留面板不闪退", "采用苹果控制中心级 NSPopover 与蓝绿滑块开关，连续点按切换样式无需反复重开菜单。", "丝滑原生交互", cBlue, 1370)
        ]

        for c in callouts {
            let cr = NSRect(x: rx, y: c.4, width: rw, height: 370)
            drawWhiteCard(ctx, rect: cr, radius: 30)
            _ = drawPillBadge(text: c.2, x: rx + 32, y: c.4 + 34, bg: c.3.withAlphaComponent(0.13), fg: c.3, fontSize: 22)
            (c.0 as NSString).draw(at: NSPoint(x: rx + 32, y: c.4 + 106), withAttributes: [.font: pFont(36, weight: .semibold), .foregroundColor: cInk])

            let para = NSMutableParagraphStyle()
            para.lineSpacing = 10
            (c.1 as NSString).draw(
                in: NSRect(x: rx + 32, y: c.4 + 172, width: rw - 64, height: 170),
                withAttributes: [.font: pFont(25, weight: .regular), .foregroundColor: cSub, .paragraphStyle: para]
            )
        }

        drawFooter(page: "03 / 04")
    }
}

// ============================================================================
// SLIDE 4: BENTO BENCHMARK & GITHUB OPEN SOURCE CTA
// ============================================================================
func makeSlide4() {
    renderSlide(filename: "Promo/04_Lightweight_OpenSource.png") { ctx in
        drawAmbientBackground(ctx, accentTopRight: cBlue, accentBottomLeft: cGreen)

        _ = drawPillBadge(text: "04 · 硬核轻量化 & 免费开源", x: 96, y: 112, bg: cBlue.withAlphaComponent(0.11), fg: cBlue, fontSize: 25)

        let titleAttrs: [NSAttributedString.Key: Any] = [.font: pFont(76, weight: .semibold), .foregroundColor: cInk]
        ("把每一兆内存" as NSString).draw(at: NSPoint(x: 96, y: 198), withAttributes: titleAttrs)
        ("都留给你真正的工作" as NSString).draw(at: NSPoint(x: 96, y: 298), withAttributes: titleAttrs)

        // Wide Comparison Bento Card (Volume / Footprint comparison)
        let compCard = NSRect(x: 96, y: 446, width: W - 192, height: 360)
        drawWhiteCard(ctx, rect: compCard, radius: 34)

        ("安装包体积直观对比" as NSString).draw(at: NSPoint(x: 142, y: 488), withAttributes: [.font: pFont(32, weight: .semibold), .foregroundColor: cInk])
        ("体积缩减 99%+" as NSString).draw(at: NSPoint(x: W - 360, y: 492), withAttributes: [.font: pFont(28, weight: .semibold), .foregroundColor: cBlue])

        // Bar 1: LiteMon 171 KB
        ("LiteMon（纯 C + AppKit 原生编译）" as NSString).draw(at: NSPoint(x: 142, y: 564), withAttributes: [.font: pFont(26, weight: .semibold), .foregroundColor: cInk])
        let liteDot = NSBezierPath(roundedRect: NSRect(x: 142, y: 612, width: 22, height: 28), xRadius: 8, yRadius: 8)
        cBlue.setFill()
        liteDot.fill()
        ("仅 171 KB" as NSString).draw(at: NSPoint(x: 180, y: 606), withAttributes: [.font: mFont(30, weight: .bold), .foregroundColor: cBlue])

        // Bar 2: Typical Electron / Heavy Monitors
        ("传统跨平台 / 重型框架监控工具" as NSString).draw(at: NSPoint(x: 142, y: 672), withAttributes: [.font: pFont(25, weight: .regular), .foregroundColor: cSub])
        let heavyBar = NSBezierPath(roundedRect: NSRect(x: 142, y: 718, width: 920, height: 28), xRadius: 8, yRadius: 8)
        NSColor(srgbRed: 0.55, green: 0.60, blue: 0.68, alpha: 0.35).setFill()
        heavyBar.fill()
        ("50 MB ~ 150 MB+" as NSString).draw(at: NSPoint(x: 1082, y: 712), withAttributes: [.font: mFont(27, weight: .semibold), .foregroundColor: cSub])

        // 2x2 Apple Bento Grid
        let gx1: CGFloat = 96
        let gap: CGFloat = 32
        let gw: CGFloat = (W - 192 - gap) * 0.5
        let gh: CGFloat = 270
        let gy1: CGFloat = 842
        let gy2: CGFloat = gy1 + gh + gap

        let bentos: [(CGFloat, CGFloat, String, String, String, NSColor)] = [
            (gx1, gy1, "< 0.15%", "极低 CPU 占用", "Mach 内核接口与 IOKit 传感器句柄一次性缓存，告别高频轮询发热", cBlue),
            (gx1 + gw + gap, gy1, "免 Sudo", "直读芯片与硬盘温度", "底层 IOHID 传感器直连，同时读取 CPU、GPU、SSD 闪存与电池温度", cGreen),
            (gx1, gy2, "0 依赖", "100% 纯净无联网", "无第三方框架、无后台常驻守护进程、无任何数据收集或网络请求", cGreen),
            (gx1 + gw + gap, gy2, "M1 ~ M4", "Apple Silicon 专属", "原生适配 macOS 13+ 全系大小核架构、APFS 数据卷与统一内存算法", cBlue)
        ]

        for b in bentos {
            let br = NSRect(x: b.0, y: b.1, width: gw, height: gh)
            drawWhiteCard(ctx, rect: br, radius: 32)
            (b.2 as NSString).draw(at: NSPoint(x: b.0 + 38, y: b.1 + 32), withAttributes: [.font: pFont(50, weight: .semibold), .foregroundColor: b.5])
            (b.3 as NSString).draw(at: NSPoint(x: b.0 + 38, y: b.1 + 108), withAttributes: [.font: pFont(30, weight: .semibold), .foregroundColor: cInk])

            let para = NSMutableParagraphStyle()
            para.lineSpacing = 6
            (b.4 as NSString).draw(
                in: NSRect(x: b.0 + 38, y: b.1 + 162, width: gw - 76, height: 90),
                withAttributes: [.font: pFont(23, weight: .regular), .foregroundColor: cSub, .paragraphStyle: para]
            )
        }

        // Bottom Dark Space-Black Open-Source CTA Card!
        let ctaRect = NSRect(x: 96, y: 1456, width: W - 192, height: 374)
        let ctaPath = NSBezierPath(roundedRect: ctaRect, xRadius: 38, yRadius: 38)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 22), blur: 48, color: NSColor(srgbRed: 0.04, green: 0.08, blue: 0.18, alpha: 0.24).cgColor)
        let darkCols = [
            NSColor(srgbRed: 0.12, green: 0.15, blue: 0.22, alpha: 1.0).cgColor,
            NSColor(srgbRed: 0.06, green: 0.08, blue: 0.12, alpha: 1.0).cgColor
        ] as CFArray
        NSColor(srgbRed: 0.08, green: 0.10, blue: 0.15, alpha: 1.0).setFill()
        ctaPath.fill()
        ctx.restoreGState()

        ctx.saveGState()
        ctaPath.addClip()
        let dGrad = CGGradient(colorsSpace: colorSpace, colors: darkCols, locations: [0, 1])!
        ctx.drawLinearGradient(dGrad, start: CGPoint(x: ctaRect.minX, y: ctaRect.minY), end: CGPoint(x: ctaRect.maxX, y: ctaRect.maxY), options: [])

        if let icon = appIconImage {
            icon.draw(in: NSRect(x: ctaRect.minX + 54, y: ctaRect.midY - 115, width: 230, height: 230))
        }

        let tx = ctaRect.minX + 324
        _ = drawPillBadge(text: "MIT License · 完全免费开源", x: tx, y: ctaRect.minY + 52, bg: cGreen.withAlphaComponent(0.22), fg: NSColor(srgbRed: 0.42, green: 0.96, blue: 0.62, alpha: 1), fontSize: 23)

        ("立即在 GitHub 获取 LiteMon" as NSString).draw(
            at: NSPoint(x: tx, y: ctaRect.minY + 124),
            withAttributes: [.font: pFont(44, weight: .semibold), .foregroundColor: NSColor.white]
        )

        // Highlighted Repo URL Pill
        let urlRect = NSRect(x: tx, y: ctaRect.minY + 204, width: 820, height: 74)
        let urlPath = NSBezierPath(roundedRect: urlRect, xRadius: 20, yRadius: 20)
        NSColor.white.withAlphaComponent(0.11).setFill()
        urlPath.fill()
        urlPath.lineWidth = 1.5
        NSColor.white.withAlphaComponent(0.22).setStroke()
        urlPath.stroke()

        ("github.com/Janve111/LiteMon" as NSString).draw(
            at: NSPoint(x: tx + 30, y: ctaRect.minY + 219),
            withAttributes: [.font: mFont(34, weight: .bold), .foregroundColor: NSColor(srgbRed: 0.45, green: 0.85, blue: 1.0, alpha: 1)]
        )

        ("支持 Releases 直接下载 .app 应用包 · 或本地 ./build.sh 一键编译" as NSString).draw(
            at: NSPoint(x: tx, y: ctaRect.minY + 300),
            withAttributes: [.font: pFont(24, weight: .regular), .foregroundColor: NSColor.white.withAlphaComponent(0.72)]
        )
        ctx.restoreGState()

        drawFooter(page: "04 / 04")
    }
}

try? FileManager.default.createDirectory(atPath: "Promo", withIntermediateDirectories: true)
makeSlide1()
makeSlide2()
makeSlide3()
makeSlide4()
print("All 4 promo slides rendered!")
