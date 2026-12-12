import Cocoa
import Darwin

// MARK: - Flipped Container for Clean Top-Down Popover Layout

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

// MARK: - Large & Crisp Metric Card View (Popover)

final class MetricCardView: NSView {
    var title: String = ""
    var actionHint: String? = nil
    var secondaryActionHint: String? = nil
    var primaryValue: String = ""
    var subtitle: String = ""
    var progress: Double = 0.0
    var accentColor: NSColor = .systemBlue
    var onClick: (() -> Void)? = nil
    var onSecondaryClick: (() -> Void)? = nil
    var separatesActions = false
    private var secondaryHitRect: NSRect = .zero

    override func resetCursorRects() {
        super.resetCursorRects()
        if onClick != nil || onSecondaryClick != nil {
            addCursorRect(bounds, cursor: .pointingHand)
        }
    }

    override func mouseUp(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if bounds.contains(pt) {
            if secondaryActionHint != nil, let onSec = onSecondaryClick, secondaryHitRect.contains(pt) {
                onSec()
                return
            }
            if let onClick = onClick {
                onClick()
                return
            }
        }
        super.mouseUp(with: event)
    }

    override func draw(_ dirtyRect: NSRect) {
        let padX: CGFloat = 16.0
        let w = bounds.width - padX * 2.0

        // 1. Title (Top-Left, 13.5pt Semibold)
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13.5, weight: .semibold),
            .foregroundColor: NSColor.labelColor
        ]
        let titleStr = title as NSString
        let titleSz = titleStr.size(withAttributes: titleAttrs)
        titleStr.draw(at: NSPoint(x: padX, y: separatesActions ? 62 : 41), withAttributes: titleAttrs)

        // Optional interactive action badges next to title
        var nextBadgeX = separatesActions ? padX : padX + titleSz.width + 8.0
        if let hint = actionHint {
            let hintAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
                .foregroundColor: NSColor.controlAccentColor
            ]
            let hSz = (hint as NSString).size(withAttributes: hintAttrs)
            (hint as NSString).draw(at: NSPoint(x: nextBadgeX, y: 42.5), withAttributes: hintAttrs)
            nextBadgeX += hSz.width + 9.0
        }

        if let secHint = secondaryActionHint {
            let secAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
                .foregroundColor: NSColor.secondaryLabelColor
            ]
            let sSz = (secHint as NSString).size(withAttributes: secAttrs)
            (secHint as NSString).draw(at: NSPoint(x: nextBadgeX, y: 42.5), withAttributes: secAttrs)
            secondaryHitRect = NSRect(x: nextBadgeX - 4.0, y: 36.0, width: sSz.width + 8.0, height: 24.0)
        } else {
            secondaryHitRect = .zero
        }

        // 2. Primary Value (Top-Right, 14pt Bold Monospaced)
        let valAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 14.0, weight: .bold),
            .foregroundColor: accentColor
        ]
        let valSize = (primaryValue as NSString).size(withAttributes: valAttrs)
        (primaryValue as NSString).draw(
            at: NSPoint(x: bounds.width - padX - valSize.width, y: separatesActions ? 62 : 41),
            withAttributes: valAttrs
        )

        // 3. Smooth 8pt Progress Bar
        let barRect = NSRect(x: padX, y: 27, width: w, height: 8.0)
        let trackPath = NSBezierPath(roundedRect: barRect, xRadius: 4.0, yRadius: 4.0)
        NSColor.quaternaryLabelColor.setFill()
        trackPath.fill()

        let clamped = max(0.0, min(1.0, progress))
        if clamped > 0.005 {
            let fillW = max(8.0, w * CGFloat(clamped))
            let fillRect = NSRect(x: padX, y: 27, width: min(w, fillW), height: 8.0)
            let fillPath = NSBezierPath(roundedRect: fillRect, xRadius: 4.0, yRadius: 4.0)
            accentColor.setFill()
            fillPath.fill()
        }

        // 4. Detailed Subtitle (Bottom, 11.5pt Monospaced)
        let subAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular),
            .foregroundColor: NSColor.secondaryLabelColor
        ]
        (subtitle as NSString).draw(at: NSPoint(x: padX, y: 6), withAttributes: subAttrs)
    }
}

// MARK: - Lightweight Per-App RAM Usage List View (Zero Cell Subview Overhead)

struct AppRAMDisplayItem {
    let displayName: String
    let icon: NSImage
    let footprintBytes: UInt64
    let processCount: Int
}

final class RAMAppListDocumentView: NSView {
    override var isFlipped: Bool { true }

    var apps: [AppRAMDisplayItem] = [] {
        didSet {
            let rowH: CGFloat = 25.0
            let h = max(130.0, CGFloat(apps.count) * rowH + 6.0)
            if abs(frame.height - h) > 0.5 {
                frame.size.height = h
            }
            needsDisplay = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let rowH: CGFloat = 25.0
        let padL: CGFloat = 20.0
        let padR: CGFloat = 18.0
        let maxBytes = max(1, apps.first?.footprintBytes ?? 1)

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail

        let nameAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12.0, weight: .medium),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraph
        ]
        let countAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: NSColor.tertiaryLabelColor
        ]
        let memAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12.0, weight: .semibold),
            .foregroundColor: NSColor.labelColor
        ]

        let mib = 1_048_576.0
        let gib = 1_073_741_824.0

        for (idx, item) in apps.enumerated() {
            let y = 3.0 + CGFloat(idx) * rowH
            let rowRect = NSRect(x: 12.0, y: y, width: bounds.width - 24.0, height: rowH)
            if !rowRect.intersects(dirtyRect) { continue }

            // Subtle zebra tint on odd rows for readability
            if idx % 2 == 1 {
                let bg = NSBezierPath(roundedRect: rowRect, xRadius: 4.0, yRadius: 4.0)
                NSColor.quaternaryLabelColor.withAlphaComponent(0.32).setFill()
                bg.fill()
            }

            // 1. 16x16 App Icon
            item.icon.draw(in: NSRect(x: padL, y: y + 4.5, width: 16.0, height: 16.0))

            // 2. Right-aligned Memory Footprint String
            let memStr: String
            if Double(item.footprintBytes) >= gib {
                memStr = String(format: "%.2f GB", Double(item.footprintBytes) / gib)
            } else {
                let mb = Double(item.footprintBytes) / mib
                memStr = (mb >= 10.0) ? String(format: "%.0f MB", mb) : String(format: "%.1f MB", mb)
            }
            let memSz = (memStr as NSString).size(withAttributes: memAttrs)
            let memX = bounds.width - padR - memSz.width
            (memStr as NSString).draw(at: NSPoint(x: memX, y: y + 4.5), withAttributes: memAttrs)

            // 3. Mini Proportional Bar (left of memory string)
            let barW: CGFloat = 44.0
            let barX = memX - barW - 10.0
            let barY = y + 10.0
            let track = NSBezierPath(roundedRect: NSRect(x: barX, y: barY, width: barW, height: 5.0), xRadius: 2.5, yRadius: 2.5)
            NSColor.quaternaryLabelColor.setFill()
            track.fill()

            let ratio = max(0.06, min(1.0, Double(item.footprintBytes) / Double(maxBytes)))
            let fill = NSBezierPath(roundedRect: NSRect(x: barX, y: barY, width: barW * CGFloat(ratio), height: 5.0), xRadius: 2.5, yRadius: 2.5)
            NSColor.systemBlue.withAlphaComponent(0.88).setFill()
            fill.fill()

            // 4. App Name + Multi-Process Count Badge
            var countW: CGFloat = 0
            var countStr = ""
            if item.processCount > 1 {
                countStr = "(\(item.processCount))"
                countW = (countStr as NSString).size(withAttributes: countAttrs).width + 4.0
            }
            let nameX = padL + 22.0
            let maxNameW = max(40.0, barX - nameX - countW - 8.0)
            let actualNameW = min(maxNameW, ceil((item.displayName as NSString).size(withAttributes: nameAttrs).width))
            (item.displayName as NSString).draw(
                in: NSRect(x: nameX, y: y + 4.5, width: actualNameW, height: 17.0),
                withAttributes: nameAttrs
            )
            if item.processCount > 1 {
                (countStr as NSString).draw(at: NSPoint(x: nameX + actualNameW + 4.0, y: y + 5.5), withAttributes: countAttrs)
            }
        }
    }
}

// MARK: - Status Bar Modes & Data Model

enum GraphMode: Int {
    case bar  = 0 // 柱形图
    case ring = 1 // 圆环图
    case text = 2 // 纯文字
}

struct BarMetricItem {
    let shortLetter: String
    let shortTitle: String
    let valueText: String
    let compactPair: String
    let inlineText: String
    let ratio: Double
    let color: NSColor
}

// MARK: - Direct Menu Bar Canvas View (Crisp @2x Vector + Native Appearance)

final class StatusBarCanvasView: NSView {
    var items: [BarMetricItem] = []
    var graphMode: GraphMode = .bar
    var showPercent: Bool = true
    var compactRows: Bool = false
    var coloredGraph: Bool = true

    override func hitTest(_ point: NSPoint) -> NSView? {
        return nil
    }

    func measureRequiredWidth() -> CGFloat {
        if items.isEmpty { return 24.0 }

        let padSide: CGFloat = 0.5
        switch graphMode {
        case .bar:
            if !compactRows {
                if showPercent {
                    let topFont = NSFont.systemFont(ofSize: 8.5, weight: .bold)
                    let botFont = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .bold)
                    var total: CGFloat = 0
                    for item in items {
                        let tw = (item.shortTitle as NSString).size(withAttributes: [.font: topFont]).width
                        let bw = (item.valueText as NSString).size(withAttributes: [.font: botFont]).width
                        total += 9.5 + ceil(max(tw, bw))
                    }
                    total += CGFloat(max(0, items.count - 1)) * 6.5
                    return ceil(total) + padSide * 2.0
                } else {
                    let cellW: CGFloat = 13.0
                    let gap: CGFloat = 3.5
                    return ceil(CGFloat(items.count) * cellW + CGFloat(max(0, items.count - 1)) * gap) + padSide * 2.0
                }
            } else {
                let colCount = (items.count + 1) / 2
                if showPercent {
                    let font = NSFont.monospacedDigitSystemFont(ofSize: 9.8, weight: .bold)
                    var total: CGFloat = 0
                    for c in 0..<colCount {
                        let topW = (items[c * 2].compactPair as NSString).size(withAttributes: [.font: font]).width
                        let botW = (c * 2 + 1 < items.count)
                            ? (items[c * 2 + 1].compactPair as NSString).size(withAttributes: [.font: font]).width
                            : 0
                        total += 6.5 + ceil(max(topW, botW))
                    }
                    total += CGFloat(max(0, colCount - 1)) * 5.5
                    return ceil(total) + padSide * 2.0
                } else {
                    let cellW: CGFloat = 13.0
                    let gap: CGFloat = 3.0
                    return ceil(CGFloat(items.count) * cellW + CGFloat(max(0, items.count - 1)) * gap) + padSide * 2.0
                }
            }

        case .ring:
            if !compactRows {
                let ringSize: CGFloat = 17.0
                if showPercent {
                    let topFont = NSFont.systemFont(ofSize: 8.5, weight: .bold)
                    let botFont = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .bold)
                    var total: CGFloat = 0
                    for item in items {
                        let tw = (item.shortTitle as NSString).size(withAttributes: [.font: topFont]).width
                        let bw = (item.valueText as NSString).size(withAttributes: [.font: botFont]).width
                        total += ringSize + 2.8 + ceil(max(tw, bw))
                    }
                    total += CGFloat(max(0, items.count - 1)) * 6.5
                    return ceil(total) + padSide * 2.0
                } else {
                    let tagFont = NSFont.systemFont(ofSize: 10.5, weight: .bold)
                    var total: CGFloat = 0
                    for item in items {
                        let lw = (item.shortLetter as NSString).size(withAttributes: [.font: tagFont]).width
                        total += ringSize + 2.8 + ceil(lw)
                    }
                    total += CGFloat(max(0, items.count - 1)) * 6.5
                    return ceil(total) + padSide * 2.0
                }
            } else {
                let colCount = (items.count + 1) / 2
                if showPercent {
                    let font = NSFont.monospacedDigitSystemFont(ofSize: 9.8, weight: .bold)
                    var total: CGFloat = 0
                    for c in 0..<colCount {
                        let topW = (items[c * 2].compactPair as NSString).size(withAttributes: [.font: font]).width
                        let botW = (c * 2 + 1 < items.count)
                            ? (items[c * 2 + 1].compactPair as NSString).size(withAttributes: [.font: font]).width
                            : 0
                        total += 11.5 + ceil(max(topW, botW))
                    }
                    total += CGFloat(max(0, colCount - 1)) * 5.5
                    return ceil(total) + padSide * 2.0
                } else {
                    let cellW: CGFloat = 16.0
                    let gap: CGFloat = 2.5
                    return ceil(CGFloat(items.count) * cellW + CGFloat(max(0, items.count - 1)) * gap) + padSide * 2.0
                }
            }

        case .text:
            if !compactRows || items.count == 1 {
                let font = NSFont.monospacedDigitSystemFont(ofSize: 12.0, weight: .semibold)
                let joined = items.map { $0.inlineText }.joined(separator: "  ")
                let w = (joined as NSString).size(withAttributes: [.font: font]).width
                return ceil(w) + padSide * 2.0
            } else {
                let font = NSFont.monospacedDigitSystemFont(ofSize: 10.2, weight: .bold)
                let colCount = (items.count + 1) / 2
                var total: CGFloat = 0
                for c in 0..<colCount {
                    let tw = (items[c * 2].inlineText as NSString).size(withAttributes: [.font: font]).width
                    let bw = (c * 2 + 1 < items.count)
                        ? (items[c * 2 + 1].inlineText as NSString).size(withAttributes: [.font: font]).width
                        : 0
                    total += ceil(max(tw, bw))
                }
                total += CGFloat(max(0, colCount - 1)) * 6.0
                return ceil(total) + padSide * 2.0
            }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let fgColor = NSColor.labelColor
        let subFgColor = fgColor.withAlphaComponent(0.82)
        let trackColor = fgColor.withAlphaComponent(0.24)
        let h = bounds.height
        let padSide: CGFloat = 0.5

        if items.isEmpty {
            let r: CGFloat = 7.5
            let ring = NSBezierPath(ovalIn: NSRect(x: bounds.midX - r, y: bounds.midY - r, width: r * 2, height: r * 2))
            ring.lineWidth = 2.2
            fgColor.setStroke()
            ring.stroke()
            return
        }

        switch graphMode {
        case .bar:
            drawBarMode(fgColor: fgColor, subFgColor: subFgColor, trackColor: trackColor, h: h, padSide: padSide)
        case .ring:
            drawRingMode(fgColor: fgColor, subFgColor: subFgColor, trackColor: trackColor, h: h, padSide: padSide)
        case .text:
            drawTextMode(fgColor: fgColor, h: h, padSide: padSide)
        }
    }

    private func drawVerticalCapsuleBar(rect: NSRect, ratio: Double, trackColor: NSColor, fillColor: NSColor, radius: CGFloat) {
        let trackPath = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        trackColor.setFill()
        trackPath.fill()

        if ratio > 0.01 {
            let fillH = max(radius * 1.4, rect.height * CGFloat(ratio))
            NSGraphicsContext.current?.saveGraphicsState()
            trackPath.addClip()
            fillColor.setFill()
            NSRect(x: rect.minX, y: rect.minY, width: rect.width, height: fillH).fill()
            NSGraphicsContext.current?.restoreGraphicsState()
        }
    }

    private func drawRingGauge(cx: CGFloat, cy: CGFloat, radius: CGFloat, lineW: CGFloat, ratio: Double, trackColor: NSColor, strokeColor: NSColor, centerLetter: String?, letterFont: NSFont, fgColor: NSColor) {
        let track = NSBezierPath()
        track.appendArc(withCenter: NSPoint(x: cx, y: cy), radius: radius, startAngle: 0, endAngle: 360)
        track.lineWidth = lineW
        trackColor.setStroke()
        track.stroke()

        if ratio > 0.005 {
            let sweep = max(15.0, min(359.5, ratio * 360.0))
            let arc = NSBezierPath()
            arc.appendArc(
                withCenter: NSPoint(x: cx, y: cy),
                radius: radius,
                startAngle: 90.0,
                endAngle: 90.0 - CGFloat(sweep),
                clockwise: true
            )
            arc.lineWidth = lineW
            arc.lineCapStyle = .round
            strokeColor.setStroke()
            arc.stroke()
        }

        if let letter = centerLetter {
            let attrs: [NSAttributedString.Key: Any] = [.font: letterFont, .foregroundColor: fgColor]
            let sz = (letter as NSString).size(withAttributes: attrs)
            let ly = cy - (letterFont.capHeight * 0.5 - letterFont.descender)
            (letter as NSString).draw(at: NSPoint(x: cx - sz.width * 0.5, y: ly), withAttributes: attrs)
        }
    }

    private func drawBarMode(fgColor: NSColor, subFgColor: NSColor, trackColor: NSColor, h: CGFloat, padSide: CGFloat) {
        if !compactRows {
            if showPercent {
                let topAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 8.5, weight: .bold),
                    .foregroundColor: subFgColor
                ]
                let botAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .bold),
                    .foregroundColor: fgColor
                ]
                var curX = padSide
                for item in items {
                    let barRect = NSRect(x: curX, y: (h - 18.0) * 0.5, width: 7.5, height: 18.0)
                    drawVerticalCapsuleBar(rect: barRect, ratio: item.ratio, trackColor: trackColor, fillColor: coloredGraph ? item.color : fgColor, radius: 2.2)

                    let tx = curX + 9.5
                    let tw = (item.shortTitle as NSString).size(withAttributes: topAttrs).width
                    let bw = (item.valueText as NSString).size(withAttributes: botAttrs).width
                    (item.shortTitle as NSString).draw(at: NSPoint(x: tx, y: h * 0.5 + 0.5), withAttributes: topAttrs)
                    (item.valueText as NSString).draw(at: NSPoint(x: tx, y: h * 0.5 - 10.5), withAttributes: botAttrs)
                    curX += 9.5 + ceil(max(tw, bw)) + 6.5
                }
            } else {
                let lblAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 8.0, weight: .bold),
                    .foregroundColor: fgColor
                ]
                let cellW: CGFloat = 13.0
                let gap: CGFloat = 3.5
                for (i, item) in items.enumerated() {
                    let x0 = padSide + CGFloat(i) * (cellW + gap)
                    let barRect = NSRect(x: x0 + 2.0, y: 8.5, width: 9.0, height: 12.5)
                    drawVerticalCapsuleBar(rect: barRect, ratio: item.ratio, trackColor: trackColor, fillColor: coloredGraph ? item.color : fgColor, radius: 2.2)
                    let sz = (item.shortLetter as NSString).size(withAttributes: lblAttrs)
                    (item.shortLetter as NSString).draw(at: NSPoint(x: x0 + (cellW - sz.width) * 0.5, y: -0.5), withAttributes: lblAttrs)
                }
            }
        } else {
            if showPercent {
                let txtAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 9.8, weight: .bold),
                    .foregroundColor: fgColor
                ]
                let colCount = (items.count + 1) / 2
                var curX = padSide
                for c in 0..<colCount {
                    let topItem = items[c * 2]
                    let topBar = NSRect(x: curX, y: h * 0.5 + 1.0, width: 4.8, height: 9.2)
                    drawVerticalCapsuleBar(rect: topBar, ratio: topItem.ratio, trackColor: trackColor, fillColor: coloredGraph ? topItem.color : fgColor, radius: 1.5)
                    (topItem.compactPair as NSString).draw(at: NSPoint(x: curX + 6.5, y: h * 0.5 - 0.2), withAttributes: txtAttrs)
                    let topW = (topItem.compactPair as NSString).size(withAttributes: txtAttrs).width

                    var botW: CGFloat = 0
                    if c * 2 + 1 < items.count {
                        let botItem = items[c * 2 + 1]
                        let botBar = NSRect(x: curX, y: h * 0.5 - 10.2, width: 4.8, height: 9.2)
                        drawVerticalCapsuleBar(rect: botBar, ratio: botItem.ratio, trackColor: trackColor, fillColor: coloredGraph ? botItem.color : fgColor, radius: 1.5)
                        (botItem.compactPair as NSString).draw(at: NSPoint(x: curX + 6.5, y: h * 0.5 - 11.2), withAttributes: txtAttrs)
                        botW = (botItem.compactPair as NSString).size(withAttributes: txtAttrs).width
                    }
                    curX += 6.5 + ceil(max(topW, botW)) + 5.5
                }
            } else {
                let lblAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 8.0, weight: .bold),
                    .foregroundColor: fgColor
                ]
                let cellW: CGFloat = 13.0
                let gap: CGFloat = 3.0
                for (i, item) in items.enumerated() {
                    let x0 = padSide + CGFloat(i) * (cellW + gap)
                    let barRect = NSRect(x: x0 + 2.0, y: 8.5, width: 9.0, height: 12.5)
                    drawVerticalCapsuleBar(rect: barRect, ratio: item.ratio, trackColor: trackColor, fillColor: coloredGraph ? item.color : fgColor, radius: 2.2)
                    let sz = (item.shortLetter as NSString).size(withAttributes: lblAttrs)
                    (item.shortLetter as NSString).draw(at: NSPoint(x: x0 + (cellW - sz.width) * 0.5, y: -0.5), withAttributes: lblAttrs)
                }
            }
        }
    }

    private func drawRingMode(fgColor: NSColor, subFgColor: NSColor, trackColor: NSColor, h: CGFloat, padSide: CGFloat) {
        if !compactRows {
            let ringSize: CGFloat = 17.0
            let radius: CGFloat = 7.1
            let lineW: CGFloat = 2.5
            let dummyFont = NSFont.systemFont(ofSize: 8.0, weight: .bold)

            if showPercent {
                let topAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 8.5, weight: .bold),
                    .foregroundColor: subFgColor
                ]
                let botAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .bold),
                    .foregroundColor: fgColor
                ]
                var curX = padSide
                for item in items {
                    let cx = curX + ringSize * 0.5
                    let cy = h * 0.5
                    drawRingGauge(
                        cx: cx, cy: cy, radius: radius, lineW: lineW, ratio: item.ratio,
                        trackColor: trackColor, strokeColor: coloredGraph ? item.color : fgColor,
                        centerLetter: nil, letterFont: dummyFont, fgColor: fgColor
                    )

                    let tx = curX + ringSize + 2.8
                    let tw = (item.shortTitle as NSString).size(withAttributes: topAttrs).width
                    let bw = (item.valueText as NSString).size(withAttributes: botAttrs).width
                    (item.shortTitle as NSString).draw(at: NSPoint(x: tx, y: h * 0.5 + 0.5), withAttributes: topAttrs)
                    (item.valueText as NSString).draw(at: NSPoint(x: tx, y: h * 0.5 - 10.5), withAttributes: botAttrs)

                    curX += ringSize + 2.8 + ceil(max(tw, bw)) + 6.5
                }
            } else {
                let tagFont = NSFont.systemFont(ofSize: 10.5, weight: .bold)
                let tagAttrs: [NSAttributedString.Key: Any] = [
                    .font: tagFont,
                    .foregroundColor: fgColor
                ]
                var curX = padSide
                for item in items {
                    let cx = curX + ringSize * 0.5
                    let cy = h * 0.5
                    drawRingGauge(
                        cx: cx, cy: cy, radius: radius, lineW: lineW, ratio: item.ratio,
                        trackColor: trackColor, strokeColor: coloredGraph ? item.color : fgColor,
                        centerLetter: nil, letterFont: dummyFont, fgColor: fgColor
                    )
                    let lw = ceil((item.shortLetter as NSString).size(withAttributes: tagAttrs).width)
                    let tagY = cy - (tagFont.capHeight * 0.5 - tagFont.descender)
                    (item.shortLetter as NSString).draw(at: NSPoint(x: curX + ringSize + 2.8, y: tagY), withAttributes: tagAttrs)
                    curX += ringSize + 2.8 + lw + 6.5
                }
            }
        } else {
            if showPercent {
                let txtAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 9.8, weight: .bold),
                    .foregroundColor: fgColor
                ]
                let dummyFont = NSFont.systemFont(ofSize: 6.0, weight: .bold)
                let colCount = (items.count + 1) / 2
                var curX = padSide
                for c in 0..<colCount {
                    let topItem = items[c * 2]
                    drawRingGauge(
                        cx: curX + 4.8, cy: h * 0.5 + 5.5, radius: 3.8, lineW: 1.8, ratio: topItem.ratio,
                        trackColor: trackColor, strokeColor: coloredGraph ? topItem.color : fgColor,
                        centerLetter: nil, letterFont: dummyFont, fgColor: fgColor
                    )
                    (topItem.compactPair as NSString).draw(at: NSPoint(x: curX + 11.5, y: h * 0.5 - 0.2), withAttributes: txtAttrs)
                    let topW = (topItem.compactPair as NSString).size(withAttributes: txtAttrs).width

                    var botW: CGFloat = 0
                    if c * 2 + 1 < items.count {
                        let botItem = items[c * 2 + 1]
                        drawRingGauge(
                            cx: curX + 4.8, cy: h * 0.5 - 5.5, radius: 3.8, lineW: 1.8, ratio: botItem.ratio,
                            trackColor: trackColor, strokeColor: coloredGraph ? botItem.color : fgColor,
                            centerLetter: nil, letterFont: dummyFont, fgColor: fgColor
                        )
                        (botItem.compactPair as NSString).draw(at: NSPoint(x: curX + 11.5, y: h * 0.5 - 11.2), withAttributes: txtAttrs)
                        botW = (botItem.compactPair as NSString).size(withAttributes: txtAttrs).width
                    }
                    curX += 11.5 + ceil(max(topW, botW)) + 5.5
                }
            } else {
                let cellW: CGFloat = 16.0
                let gap: CGFloat = 2.5
                let letterFont = NSFont.systemFont(ofSize: 7.2, weight: .bold)
                for (i, item) in items.enumerated() {
                    let cx = padSide + CGFloat(i) * (cellW + gap) + cellW * 0.5
                    drawRingGauge(
                        cx: cx, cy: h * 0.5, radius: 6.7, lineW: 2.0, ratio: item.ratio,
                        trackColor: trackColor, strokeColor: coloredGraph ? item.color : fgColor,
                        centerLetter: item.shortLetter, letterFont: letterFont, fgColor: fgColor
                    )
                }
            }
        }
    }

    private func drawTextMode(fgColor: NSColor, h: CGFloat, padSide: CGFloat) {
        if !compactRows || items.count == 1 {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 12.0, weight: .semibold),
                .foregroundColor: fgColor
            ]
            let txt = items.map { $0.inlineText }.joined(separator: "  ")
            let sz = (txt as NSString).size(withAttributes: attrs)
            (txt as NSString).draw(at: NSPoint(x: padSide, y: (h - sz.height) * 0.5), withAttributes: attrs)
        } else {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 10.2, weight: .bold),
                .foregroundColor: fgColor
            ]
            let colCount = (items.count + 1) / 2
            var curX = padSide
            for c in 0..<colCount {
                let topTxt = items[c * 2].inlineText
                let topW = (topTxt as NSString).size(withAttributes: attrs).width
                (topTxt as NSString).draw(at: NSPoint(x: curX, y: h * 0.5 - 0.2), withAttributes: attrs)

                var botW: CGFloat = 0
                if c * 2 + 1 < items.count {
                    let botTxt = items[c * 2 + 1].inlineText
                    botW = (botTxt as NSString).size(withAttributes: attrs).width
                    (botTxt as NSString).draw(at: NSPoint(x: curX, y: h * 0.5 - 11.0), withAttributes: attrs)
                }
                curX += ceil(max(topW, botW)) + 6.0
            }
        }
    }
}

// MARK: - Apple Control Center Blue/Green Pill & Switch Controls

final class PillToggleButton: NSControl {
    var titleText: String
    var isOn: Bool = false { didSet { needsDisplay = true } }
    var activeColor: NSColor = .systemBlue

    init(title: String, frame: NSRect, target: AnyObject?, action: Selector) {
        self.titleText = title
        super.init(frame: frame)
        self.target = target
        self.action = action
    }

    required init?(coder: NSCoder) { fatalError() }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .pointingHand)
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        isOn.toggle()
        sendAction(action, to: target)
    }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds, xRadius: 6.5, yRadius: 6.5)
        if isOn {
            activeColor.setFill()
        } else {
            NSColor.quaternaryLabelColor.withAlphaComponent(0.65).setFill()
        }
        path.fill()

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12.0, weight: isOn ? .semibold : .medium),
            .foregroundColor: isOn ? NSColor.white : NSColor.labelColor
        ]
        let sz = (titleText as NSString).size(withAttributes: attrs)
        (titleText as NSString).draw(
            at: NSPoint(x: (bounds.width - sz.width) * 0.5, y: (bounds.height - sz.height) * 0.5),
            withAttributes: attrs
        )
    }
}

final class PillSegmentedControl: NSControl {
    let segments: [String]
    var selectedSegment: Int = 0 { didSet { needsDisplay = true } }
    var activeColor: NSColor = .systemBlue

    init(labels: [String], frame: NSRect, target: AnyObject?, action: Selector) {
        self.segments = labels
        super.init(frame: frame)
        self.target = target
        self.action = action
    }

    required init?(coder: NSCoder) { fatalError() }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .pointingHand)
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled, !segments.isEmpty else { return }
        let pt = convert(event.locationInWindow, from: nil)
        let segW = bounds.width / CGFloat(segments.count)
        let idx = max(0, min(segments.count - 1, Int(pt.x / segW)))
        if idx != selectedSegment {
            selectedSegment = idx
            sendAction(action, to: target)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let track = NSBezierPath(roundedRect: bounds, xRadius: 7.0, yRadius: 7.0)
        NSColor.quaternaryLabelColor.withAlphaComponent(0.65).setFill()
        track.fill()

        guard !segments.isEmpty else { return }
        let segW = bounds.width / CGFloat(segments.count)

        let selRect = NSRect(
            x: CGFloat(selectedSegment) * segW + 2.0,
            y: 2.0,
            width: segW - 4.0,
            height: bounds.height - 4.0
        )
        let thumb = NSBezierPath(roundedRect: selRect, xRadius: 5.5, yRadius: 5.5)
        activeColor.setFill()
        thumb.fill()

        for (i, label) in segments.enumerated() {
            let active = (i == selectedSegment)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 12.0, weight: active ? .semibold : .medium),
                .foregroundColor: active ? NSColor.white : NSColor.labelColor
            ]
            let sz = (label as NSString).size(withAttributes: attrs)
            let sx = CGFloat(i) * segW + (segW - sz.width) * 0.5
            let sy = (bounds.height - sz.height) * 0.5
            (label as NSString).draw(at: NSPoint(x: sx, y: sy), withAttributes: attrs)
        }
    }
}

final class AppleSlideSwitch: NSControl {
    let titleText: String
    var isOn: Bool = false { didSet { needsDisplay = true } }
    var onColor: NSColor = .systemGreen

    init(title: String, frame: NSRect, target: AnyObject?, action: Selector) {
        self.titleText = title
        super.init(frame: frame)
        self.target = target
        self.action = action
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isEnabled: Bool {
        didSet { needsDisplay = true }
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        if isEnabled {
            addCursorRect(bounds, cursor: .pointingHand)
        }
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        isOn.toggle()
        sendAction(action, to: target)
    }

    override func draw(_ dirtyRect: NSRect) {
        let alphaFactor: CGFloat = isEnabled ? 1.0 : 0.42
        let swW: CGFloat = 32.0
        let swH: CGFloat = 18.0
        let swY = (bounds.height - swH) * 0.5
        let swRect = NSRect(x: 0, y: swY, width: swW, height: swH)

        let track = NSBezierPath(roundedRect: swRect, xRadius: swH * 0.5, yRadius: swH * 0.5)
        if isOn {
            onColor.withAlphaComponent(alphaFactor).setFill()
        } else {
            NSColor.tertiaryLabelColor.withAlphaComponent(0.45 * alphaFactor).setFill()
        }
        track.fill()

        let knobD: CGFloat = 14.0
        let knobX: CGFloat = isOn ? (swW - knobD - 2.0) : 2.0
        let knobRect = NSRect(x: knobX, y: swY + 2.0, width: knobD, height: knobD)
        let knob = NSBezierPath(ovalIn: knobRect)
        NSColor.white.withAlphaComponent(isEnabled ? 0.98 : 0.7).setFill()
        knob.fill()

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12.0, weight: .regular),
            .foregroundColor: NSColor.labelColor.withAlphaComponent(alphaFactor)
        ]
        let sz = (titleText as NSString).size(withAttributes: attrs)
        (titleText as NSString).draw(at: NSPoint(x: swW + 6.0, y: (bounds.height - sz.height) * 0.5), withAttributes: attrs)
    }
}

// MARK: - App Delegate & Persistent Popover Controller

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private var statusCanvas: StatusBarCanvasView!
    private let popover = NSPopover()
    private var popoverRoot: FlippedView!
    private var globalClickMonitor: Any?

    // Popover metric cards & separators
    private let cpuView  = MetricCardView()
    private var sepCPU: NSBox!
    private let gpuView  = MetricCardView()
    private var sepGPU: NSBox!
    private let ramView  = MetricCardView()
    private var sepRAM: NSBox!

    // Collapsible Per-App RAM List under RAM Card
    private var ramAppsScroll: NSScrollView!
    private let ramAppsDoc = RAMAppListDocumentView(frame: NSRect(x: 0, y: 0, width: 360, height: 130))
    private var sepRAMApps: NSBox!

    // Lower section container (ROM + Temp + Power/ScreenTime + Settings)
    private let bottomContainer = FlippedView()
    private let romView   = MetricCardView()
    private let tempView  = MetricCardView()
    private let powerView = MetricCardView()

    // Cached app localized name & 16x16 icon
    private var appMetaCache: [String: (name: String, icon: NSImage)] = [:]
    private lazy var genericProcIcon: NSImage = {
        return NSImage(systemSymbolName: "gearshape.fill", accessibilityDescription: nil) ?? NSImage(size: NSSize(width: 16, height: 16))
    }()

    // Popover interactive controls
    private var chkCPU: PillToggleButton!
    private var chkGPU: PillToggleButton!
    private var chkRAM: PillToggleButton!
    private var chkROM: PillToggleButton!
    private var chkTemp: PillToggleButton!
    private var chkPower: PillToggleButton!

    private var segMode: PillSegmentedControl!
    private var segLayout: PillSegmentedControl!
    private var chkPercent: AppleSlideSwitch!
    private var chkColor: AppleSlideSwitch!
    private var segRate: PillSegmentedControl!
    private var chkLogin: AppleSlideSwitch!
    private var tipLabel: NSTextField!

    private var timer: Timer?
    private var isScreenAsleep = false
    private var tickCounter = 0

    private var powerStats: PowerStats!

    private var diskTotalBytes: UInt64 = 0
    private var diskAvailBytes: UInt64 = 0

    private let defaults = UserDefaults.standard
    private var showCPU: Bool        { didSet { defaults.set(showCPU, forKey: "showCPU"); refreshNow() } }
    private var showGPU: Bool        { didSet { defaults.set(showGPU, forKey: "showGPU"); refreshNow() } }
    private var showRAM: Bool        { didSet { defaults.set(showRAM, forKey: "showRAM"); refreshNow() } }
    private var showROM: Bool        { didSet { defaults.set(showROM, forKey: "showROM"); refreshNow() } }
    private var showTemp: Bool       { didSet { defaults.set(showTemp, forKey: "showTemp"); refreshNow() } }
    private var showPower: Bool      { didSet { defaults.set(showPower, forKey: "showPower"); refreshNow() } }
    private var showSessionPower: Bool {
        didSet {
            defaults.set(showSessionPower, forKey: "showSessionPower")
            powerView.actionHint = showSessionPower ? "⇄ 计次" : "⇄ 今日"
            refreshNow()
        }
    }
    private var graphMode: GraphMode { didSet { defaults.set(graphMode.rawValue, forKey: "graphMode"); refreshNow() } }
    private var showPercent: Bool    { didSet { defaults.set(showPercent, forKey: "showPercent"); refreshNow() } }
    private var compactRows: Bool    { didSet { defaults.set(compactRows, forKey: "compactRows"); refreshNow() } }
    private var coloredGraph: Bool   { didSet { defaults.set(coloredGraph, forKey: "coloredGraph"); refreshNow() } }
    private var expandRAMApps: Bool  {
        didSet {
            defaults.set(expandRAMApps, forKey: "expandRAMApps")
            layoutPopoverSections()
            if expandRAMApps && popover.isShown {
                refreshTopRAMApps()
            }
            ramView.actionHint = expandRAMApps ? "▾ 应用排行" : "▸ 应用排行"
            ramView.needsDisplay = true
        }
    }
    private var intervalSec: Double  { didSet { defaults.set(intervalSec, forKey: "intervalSec"); restartTimer() } }

    override init() {
        defaults.register(defaults: [
            "showCPU": true,
            "showGPU": true,
            "showRAM": true,
            "showROM": false,
            "showTemp": true,
            "showPower": false,
            "showSessionPower": false,
            "graphMode": GraphMode.bar.rawValue,
            "showPercent": true,
            "compactRows": false,
            "coloredGraph": true,
            "expandRAMApps": true,
            "intervalSec": 2.0
        ])
        showCPU          = defaults.bool(forKey: "showCPU")
        showGPU          = defaults.bool(forKey: "showGPU")
        showRAM          = defaults.bool(forKey: "showRAM")
        showROM          = defaults.bool(forKey: "showROM")
        showTemp         = defaults.bool(forKey: "showTemp")
        showPower        = defaults.bool(forKey: "showPower")
        showSessionPower = defaults.bool(forKey: "showSessionPower")
        graphMode        = GraphMode(rawValue: defaults.integer(forKey: "graphMode")) ?? .bar
        showPercent      = defaults.bool(forKey: "showPercent")
        compactRows      = defaults.bool(forKey: "compactRows")
        coloredGraph     = defaults.bool(forKey: "coloredGraph")
        expandRAMApps    = defaults.bool(forKey: "expandRAMApps")
        let savedInterval = defaults.double(forKey: "intervalSec")
        intervalSec = (savedInterval >= 1.0) ? savedInterval : 2.0
        super.init()
        powerStats = PowerStats(defaults: defaults)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        sensors_init()
        pollDiskSpace()

        statusItem = NSStatusBar.system.statusItem(withLength: 80)
        statusItem.isVisible = true
        if let btn = statusItem.button {
            btn.title = ""
            btn.target = self
            btn.action = #selector(togglePopover(_:))
            btn.sendAction(on: [.leftMouseUp, .rightMouseUp])

            statusCanvas = StatusBarCanvasView(frame: NSRect(x: 0, y: 0, width: 80, height: 22))
            statusCanvas.autoresizingMask = [.width, .height]
            btn.addSubview(statusCanvas)
        }

        setupPopover()
        isScreenAsleep = !Self.hasAwakeDisplay()

        let wsnc = NSWorkspace.shared.notificationCenter
        wsnc.addObserver(self, selector: #selector(onScreensSleep), name: NSWorkspace.screensDidSleepNotification, object: nil)
        wsnc.addObserver(self, selector: #selector(onScreensWake), name: NSWorkspace.screensDidWakeNotification, object: nil)
        wsnc.addObserver(self, selector: #selector(onScreensSleep), name: NSWorkspace.willSleepNotification, object: nil)
        wsnc.addObserver(self, selector: #selector(onScreensWake), name: NSWorkspace.didWakeNotification, object: nil)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self = self else { return }
            self.refreshNow()
            self.restartTimer()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                guard let self = self else { return }
                if self.isOccludedByNotch() && !self.compactRows {
                    self.compactRows = true
                    self.syncControls()
                }
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openPopover()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        flushScreenOnDelta(with: nil)
        savePowerStats()
        removeGlobalClickMonitor()
        timer?.invalidate()
        sensors_cleanup()
    }

    private static func hasAwakeDisplay() -> Bool {
        var displays = [CGDirectDisplayID](repeating: 0, count: 32)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(displays.count), &displays, &count) == .success else {
            return false
        }
        return displays.prefix(Int(count)).contains { CGDisplayIsAsleep($0) == 0 }
    }

    @objc private func onScreensSleep() {
        guard !isScreenAsleep else { return }
        flushScreenOnDelta(with: nil)
        isScreenAsleep = true
        powerStats.breakInterval()
        savePowerStats()
        timer?.invalidate()
        timer = nil
    }

    @objc private func onScreensWake() {
        // A system dark wake does not necessarily wake any display.
        guard isScreenAsleep, Self.hasAwakeDisplay() else { return }
        isScreenAsleep = false
        powerStats.breakInterval()
        refreshNow()
        restartTimer()
    }

    // MARK: - Screen-On Time & Battery/Energy Persistence

    private func savePowerStats() {
        powerStats.save(to: defaults)
    }

    private func flushScreenOnDelta(with snap: SystemSnapshot?) {
        let sample = snap.map {
            PowerSample(onBattery: $0.hasBattery && !$0.isExternalPower && !$0.isCharging,
                        percent: Int($0.batteryPercent), currentMAh: Int($0.rawCurrentmAh),
                        fullMAh: Int($0.rawMaxmAh), watts: $0.systemPowerWatts)
        }
        powerStats.record(sample, now: Date(), uptime: ProcessInfo.processInfo.systemUptime,
                          screenOn: !isScreenAsleep, maxGap: max(8, intervalSec * 3.5))
    }

    private func resetCurrentPowerScope() {
        refreshNow()
        powerStats.reset(session: showSessionPower)
        savePowerStats()
        refreshNow()
    }

    private static func formatScreenDuration(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        if total < 60 {
            return "\(total)s"
        }
        let mins = total / 60
        if mins < 60 {
            return "\(mins)m"
        }
        let hrs = mins / 60
        let remMins = mins % 60
        return "\(hrs)h \(remMins)m"
    }

    private static func formatCompactScreenDuration(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        if total < 60 { return "\(total)s" }
        let mins = total / 60
        if mins < 60 { return "\(mins)m" }
        return String(format: "%.1fh", Double(total) / 3600.0)
    }

    // MARK: - Popover Construction

    private func makeSeparator(y: CGFloat, width: CGFloat, inset: CGFloat = 0) -> NSBox {
        let box = NSBox(frame: NSRect(x: inset, y: y, width: width - inset * 2.0, height: 1))
        box.boxType = .separator
        return box
    }

    private func makeLabel(_ text: String, frame: NSRect, size: CGFloat = 12.5, weight: NSFont.Weight = .medium, color: NSColor = .labelColor) -> NSTextField {
        let lbl = NSTextField(labelWithString: text)
        lbl.frame = frame
        lbl.font = NSFont.systemFont(ofSize: size, weight: weight)
        lbl.textColor = color
        return lbl
    }

    private func makeCheckbox(_ title: String, frame: NSRect, action: Selector) -> NSButton {
        let btn = NSButton(checkboxWithTitle: title, target: self, action: action)
        btn.frame = frame
        btn.font = NSFont.systemFont(ofSize: 12.5, weight: .regular)
        return btn
    }

    private func setupPopover() {
        let w: CGFloat = 360
        popoverRoot = FlippedView(frame: NSRect(x: 0, y: 0, width: w, height: 558))

        // Header Bar with App Icon
        let iconView = NSImageView(frame: NSRect(x: 15, y: 8, width: 22, height: 22))
        iconView.image = NSApp.applicationIconImage
        iconView.imageScaling = .scaleProportionallyUpOrDown
        popoverRoot.addSubview(iconView)

        popoverRoot.addSubview(makeLabel("LiteMon 性能监控", frame: NSRect(x: 42, y: 9, width: 180, height: 20), size: 13.5, weight: .bold))

        let btnAct = NSButton(title: "活动监视器 ↗", target: self, action: #selector(openActivityMonitor))
        btnAct.frame = NSRect(x: w - 114, y: 7, width: 100, height: 24)
        btnAct.bezelStyle = .recessed
        btnAct.isBordered = false
        btnAct.font = NSFont.systemFont(ofSize: 12.0, weight: .medium)
        btnAct.contentTintColor = .secondaryLabelColor
        popoverRoot.addSubview(btnAct)

        popoverRoot.addSubview(makeSeparator(y: 37, width: w))

        // Top 3 Cards: CPU, GPU, RAM
        cpuView.frame = NSRect(x: 0, y: 38, width: w, height: 65)
        popoverRoot.addSubview(cpuView)
        sepCPU = makeSeparator(y: 103, width: w, inset: 14)
        popoverRoot.addSubview(sepCPU)

        gpuView.frame = NSRect(x: 0, y: 104, width: w, height: 65)
        popoverRoot.addSubview(gpuView)
        sepGPU = makeSeparator(y: 169, width: w, inset: 14)
        popoverRoot.addSubview(sepGPU)

        ramView.frame = NSRect(x: 0, y: 170, width: w, height: 65)
        ramView.actionHint = expandRAMApps ? "▾ 应用排行" : "▸ 应用排行"
        ramView.onClick = { [weak self] in
            self?.expandRAMApps.toggle()
        }
        popoverRoot.addSubview(ramView)
        sepRAM = makeSeparator(y: 235, width: w, inset: 14)
        popoverRoot.addSubview(sepRAM)

        // Expandable Per-App RAM Scroll View (5+ visible rows, scrollable up to Top 20)
        ramAppsScroll = NSScrollView(frame: NSRect(x: 0, y: 236, width: w, height: 130))
        ramAppsScroll.drawsBackground = false
        ramAppsScroll.borderType = .noBorder
        ramAppsScroll.hasVerticalScroller = true
        ramAppsScroll.autohidesScrollers = true
        ramAppsScroll.scrollerStyle = .overlay
        ramAppsScroll.documentView = ramAppsDoc
        popoverRoot.addSubview(ramAppsScroll)

        sepRAMApps = makeSeparator(y: 366, width: w, inset: 14)
        popoverRoot.addSubview(sepRAMApps)

        // Bottom Container: ROM Card + Temp Card + Power/ScreenTime Card + Settings (height = 422)
        let bottomH: CGFloat = 422
        bottomContainer.frame = NSRect(x: 0, y: 236, width: w, height: bottomH)
        popoverRoot.addSubview(bottomContainer)

        romView.frame = NSRect(x: 0, y: 0, width: w, height: 65)
        bottomContainer.addSubview(romView)
        bottomContainer.addSubview(makeSeparator(y: 65, width: w, inset: 14))

        tempView.frame = NSRect(x: 0, y: 66, width: w, height: 65)
        bottomContainer.addSubview(tempView)
        bottomContainer.addSubview(makeSeparator(y: 131, width: w, inset: 14))

        powerView.frame = NSRect(x: 0, y: 132, width: w, height: 86)
        powerView.separatesActions = true
        powerView.actionHint = showSessionPower ? "⇄ 计次" : "⇄ 今日"
        powerView.secondaryActionHint = "↺ 重置"
        powerView.onClick = { [weak self] in
            self?.showSessionPower.toggle()
        }
        powerView.onSecondaryClick = { [weak self] in
            self?.resetCurrentPowerScope()
        }
        bottomContainer.addSubview(powerView)
        bottomContainer.addSubview(makeSeparator(y: 218, width: w, inset: 14))

        // Settings inside bottomContainer (y offset relative to bottomContainer)
        bottomContainer.addSubview(makeLabel("状态栏显示内容", frame: NSRect(x: 16, y: 227, width: 110, height: 18), size: 12.0, weight: .semibold, color: .secondaryLabelColor))

        tipLabel = makeLabel("", frame: NSRect(x: 126, y: 227, width: 218, height: 18), size: 11.0, weight: .medium, color: .systemOrange)
        tipLabel.alignment = .right
        bottomContainer.addSubview(tipLabel)

        chkCPU   = PillToggleButton(title: "CPU",  frame: NSRect(x: 16.0,  y: 249, width: 50, height: 25), target: self, action: #selector(onToggleCPU))
        chkGPU   = PillToggleButton(title: "GPU",  frame: NSRect(x: 71.6,  y: 249, width: 50, height: 25), target: self, action: #selector(onToggleGPU))
        chkRAM   = PillToggleButton(title: "RAM",  frame: NSRect(x: 127.2, y: 249, width: 50, height: 25), target: self, action: #selector(onToggleRAM))
        chkROM   = PillToggleButton(title: "ROM",  frame: NSRect(x: 182.8, y: 249, width: 50, height: 25), target: self, action: #selector(onToggleROM))
        chkTemp  = PillToggleButton(title: "温度", frame: NSRect(x: 238.4, y: 249, width: 50, height: 25), target: self, action: #selector(onToggleTemp))
        chkPower = PillToggleButton(title: "续航", frame: NSRect(x: 294.0, y: 249, width: 50, height: 25), target: self, action: #selector(onTogglePower))
        for c in [chkCPU!, chkGPU!, chkRAM!, chkROM!, chkTemp!, chkPower!] { bottomContainer.addSubview(c) }

        bottomContainer.addSubview(makeLabel("图形样式", frame: NSRect(x: 16, y: 286, width: 64, height: 20)))
        segMode = PillSegmentedControl(labels: ["柱形图", "圆环图", "纯文字"], frame: NSRect(x: 84, y: 283, width: 260, height: 26), target: self, action: #selector(onChangeMode))
        bottomContainer.addSubview(segMode)

        bottomContainer.addSubview(makeLabel("排版尺寸", frame: NSRect(x: 16, y: 319, width: 64, height: 20)))
        segLayout = PillSegmentedControl(labels: ["单排大尺寸", "双排紧凑 (防刘海)"], frame: NSRect(x: 84, y: 316, width: 260, height: 26), target: self, action: #selector(onChangeLayout))
        bottomContainer.addSubview(segLayout)

        chkPercent = AppleSlideSwitch(title: "同时显示百分比", frame: NSRect(x: 16,  y: 350, width: 164, height: 22), target: self, action: #selector(onTogglePercent))
        chkColor   = AppleSlideSwitch(title: "彩色负载变色",   frame: NSRect(x: 194, y: 350, width: 150, height: 22), target: self, action: #selector(onToggleColor))
        bottomContainer.addSubview(chkPercent)
        bottomContainer.addSubview(chkColor)

        bottomContainer.addSubview(makeSeparator(y: 380, width: w, inset: 16))

        bottomContainer.addSubview(makeLabel("刷新", frame: NSRect(x: 16, y: 391, width: 34, height: 20), size: 12.0, weight: .regular, color: .secondaryLabelColor))
        segRate = PillSegmentedControl(labels: ["1秒", "2秒", "5秒"], frame: NSRect(x: 48, y: 388, width: 120, height: 24), target: self, action: #selector(onChangeRate))
        bottomContainer.addSubview(segRate)

        chkLogin = AppleSlideSwitch(title: "开机自启", frame: NSRect(x: 178, y: 389, width: 98, height: 22), target: self, action: #selector(onToggleLogin))
        bottomContainer.addSubview(chkLogin)

        let btnQuit = NSButton(title: "退出", target: self, action: #selector(quitApp))
        btnQuit.frame = NSRect(x: w - 70, y: 387, width: 56, height: 26)
        btnQuit.bezelStyle = .rounded
        btnQuit.font = NSFont.systemFont(ofSize: 12.0, weight: .medium)
        bottomContainer.addSubview(btnQuit)

        let vc = NSViewController()
        vc.view = popoverRoot
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = vc
        popover.delegate = self

        layoutPopoverSections()
        syncControls()
    }

    private func layoutPopoverSections() {
        let w: CGFloat = 360
        let bottomH: CGFloat = 422
        bottomContainer.frame.size = NSSize(width: w, height: bottomH)
        if expandRAMApps {
            ramAppsScroll.isHidden = false
            sepRAMApps.isHidden = false
            bottomContainer.frame.origin.y = 367
            let totalH: CGFloat = 367 + bottomH
            popoverRoot.frame.size = NSSize(width: w, height: totalH)
            popover.contentSize = NSSize(width: w, height: totalH)
        } else {
            ramAppsScroll.isHidden = true
            sepRAMApps.isHidden = true
            bottomContainer.frame.origin.y = 236
            let totalH: CGFloat = 236 + bottomH
            popoverRoot.frame.size = NSSize(width: w, height: totalH)
            popover.contentSize = NSSize(width: w, height: totalH)
        }
    }

    private func syncControls() {
        chkCPU.isOn   = showCPU
        chkGPU.isOn   = showGPU
        chkRAM.isOn   = showRAM
        chkROM.isOn   = showROM
        chkTemp.isOn  = showTemp
        chkPower.isOn = showPower

        segMode.selectedSegment = graphMode.rawValue
        segLayout.selectedSegment = compactRows ? 1 : 0

        chkPercent.isOn = showPercent
        chkPercent.isEnabled = (graphMode != .text)

        chkColor.isOn = coloredGraph
        chkColor.isEnabled = (graphMode != .text)

        if abs(intervalSec - 1.0) < 0.1 { segRate.selectedSegment = 0 }
        else if abs(intervalSec - 2.0) < 0.1 { segRate.selectedSegment = 1 }
        else { segRate.selectedSegment = 2 }

        chkLogin.isOn = FileManager.default.fileExists(atPath: launchAgentPath)
    }

    // MARK: - Popover Show / Hide

    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
        } else {
            openPopover()
        }
    }

    private func openPopover() {
        guard let btn = statusItem.button else { return }
        tipLabel.stringValue = ""
        pollDiskSpace()
        syncControls()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: btn.bounds, of: btn, preferredEdge: .minY)
        refreshNow()

        if globalClickMonitor == nil {
            globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                self?.popover.performClose(nil)
            }
        }
    }

    func popoverDidClose(_ notification: Notification) {
        savePowerStats()
        removeGlobalClickMonitor()
    }

    private func removeGlobalClickMonitor() {
        if let monitor = globalClickMonitor {
            NSEvent.removeMonitor(monitor)
            globalClickMonitor = nil
        }
    }

    // MARK: - Polling & Rendering

    private func restartTimer() {
        timer?.invalidate()
        guard !isScreenAsleep else { return }
        let t = Timer(timeInterval: intervalSec, repeats: true) { [weak self] _ in
            self?.tick()
        }
        t.tolerance = intervalSec * 0.15
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        tickCounter += 1
        if showROM && (tickCounter % 5 == 0) {
            pollDiskSpace()
        }
        refreshNow()
        if tickCounter % 30 == 0 {
            savePowerStats()
        }
    }

    private func pollDiskSpace() {
        let url = URL(fileURLWithPath: "/System/Volumes/Data")
        if let vals = try? url.resourceValues(forKeys: [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]) {
            if let total = vals.volumeTotalCapacity, total > 0 {
                diskTotalBytes = UInt64(total)
            }
            if let impAvail = vals.volumeAvailableCapacityForImportantUsage, impAvail > 0 {
                diskAvailBytes = UInt64(impAvail)
            } else if let stdAvail = vals.volumeAvailableCapacity, stdAvail > 0 {
                diskAvailBytes = UInt64(stdAvail)
            }
        }
    }

    // Only runs when popover is open & RAM app list is expanded!
    private func refreshTopRAMApps() {
        var rawEntries = [AppRAMEntry](repeating: AppRAMEntry(), count: Int(MAX_TOP_RAM_APPS))
        let count = Int(sensors_top_ram_apps(&rawEntries, MAX_TOP_RAM_APPS))

        if appMetaCache.count > 80 {
            appMetaCache.removeAll(keepingCapacity: true)
        }

        let fm = FileManager.default
        let ws = NSWorkspace.shared
        var displayItems: [AppRAMDisplayItem] = []
        displayItems.reserveCapacity(count)

        for i in 0..<count {
            var entry = rawEntries[i]
            let fallbackName = withUnsafePointer(to: &entry.name) {
                $0.withMemoryRebound(to: CChar.self, capacity: 96) { String(cString: $0) }
            }
            let bundlePath = withUnsafePointer(to: &entry.appPath) {
                $0.withMemoryRebound(to: CChar.self, capacity: 384) { String(cString: $0) }
            }

            let resolvedName: String
            let resolvedIcon: NSImage

            if !bundlePath.isEmpty {
                if let cached = appMetaCache[bundlePath] {
                    resolvedName = cached.name
                    resolvedIcon = cached.icon
                } else {
                    var disp = fm.displayName(atPath: bundlePath)
                    if disp.hasSuffix(".app") {
                        disp = String(disp.dropLast(4))
                    }
                    let finalName = disp.isEmpty ? fallbackName : disp
                    let icon = ws.icon(forFile: bundlePath)
                    icon.size = NSSize(width: 16, height: 16)
                    appMetaCache[bundlePath] = (finalName, icon)
                    resolvedName = finalName
                    resolvedIcon = icon
                }
            } else {
                resolvedName = fallbackName
                resolvedIcon = genericProcIcon
            }

            displayItems.append(AppRAMDisplayItem(
                displayName: resolvedName,
                icon: resolvedIcon,
                footprintBytes: entry.footprintBytes,
                processCount: Int(entry.processCount)
            ))
        }

        ramAppsDoc.apps = displayItems
    }

    private func loadColor(_ pct: Double) -> NSColor {
        if pct >= 90.0 { return .systemRed }
        return .systemBlue
    }

    private func barGaugeColor(_ pct: Double) -> NSColor {
        if pct >= 85.0 { return NSColor(srgbRed: 1.0, green: 0.27, blue: 0.23, alpha: 1.0) }
        if pct >= 65.0 { return NSColor(srgbRed: 1.0, green: 0.62, blue: 0.04, alpha: 1.0) }
        return NSColor(srgbRed: 0.19, green: 0.82, blue: 0.35, alpha: 1.0)
    }

    private func tempColor(_ celsius: Double) -> NSColor {
        if celsius >= 88.0 { return .systemRed }
        return .systemGreen
    }

    private func refreshNow() {
        autoreleasepool {
            var snap = SystemSnapshot()
            let isOpen = popover.isShown
            let needGPU  = isOpen || showGPU
            let needTemp = isOpen || showTemp
            sensors_poll(&snap, needGPU, needTemp)
            flushScreenOnDelta(with: snap)

            updateStatusBar(with: snap)

            if isOpen {
                updatePopoverCards(with: snap)
                if expandRAMApps {
                    refreshTopRAMApps()
                }
            }
        }
    }

    private func activeBarItems(from snap: SystemSnapshot) -> [BarMetricItem] {
        var items: [BarMetricItem] = []

        if showCPU {
            let v = Int(snap.cpuTotalPercent.rounded())
            items.append(BarMetricItem(
                shortLetter: "C",
                shortTitle: "CPU",
                valueText: String(format: "%2d%%", v),
                compactPair: String(format: "C%2d%%", v),
                inlineText: String(format: "C %2d%%", v),
                ratio: max(0.0, min(1.0, snap.cpuTotalPercent / 100.0)),
                color: barGaugeColor(snap.cpuTotalPercent)
            ))
        }
        if showGPU {
            let v = Int(snap.gpuUtilPercent.rounded())
            items.append(BarMetricItem(
                shortLetter: "G",
                shortTitle: "GPU",
                valueText: String(format: "%2d%%", v),
                compactPair: String(format: "G%2d%%", v),
                inlineText: String(format: "G %2d%%", v),
                ratio: max(0.0, min(1.0, snap.gpuUtilPercent / 100.0)),
                color: barGaugeColor(snap.gpuUtilPercent)
            ))
        }
        if showRAM {
            let v = Int(snap.ramPercent.rounded())
            items.append(BarMetricItem(
                shortLetter: "R",
                shortTitle: "RAM",
                valueText: String(format: "%2d%%", v),
                compactPair: String(format: "R%2d%%", v),
                inlineText: String(format: "R %2d%%", v),
                ratio: max(0.0, min(1.0, snap.ramPercent / 100.0)),
                color: barGaugeColor(snap.ramPercent)
            ))
        }
        if showROM {
            let used = diskTotalBytes > diskAvailBytes ? (diskTotalBytes - diskAvailBytes) : 0
            let pct = diskTotalBytes > 0 ? (Double(used) * 100.0 / Double(diskTotalBytes)) : 0.0
            let v = Int(pct.rounded())
            items.append(BarMetricItem(
                shortLetter: "D",
                shortTitle: "ROM",
                valueText: String(format: "%2d%%", v),
                compactPair: String(format: "D%2d%%", v),
                inlineText: String(format: "D %2d%%", v),
                ratio: max(0.0, min(1.0, pct / 100.0)),
                color: barGaugeColor(pct)
            ))
        }
        if showTemp {
            let hasT = snap.cpuTempAvg > 0
            let tInt = hasT ? Int(snap.cpuTempAvg.rounded()) : 0
            let norm = hasT ? max(0.0, min(1.0, (snap.cpuTempAvg - 25.0) / 75.0)) : 0.0
            let tCol: NSColor = snap.cpuTempAvg >= 85.0
                ? NSColor(srgbRed: 1.0, green: 0.27, blue: 0.23, alpha: 1.0)
                : (snap.cpuTempAvg >= 68.0
                    ? NSColor(srgbRed: 1.0, green: 0.62, blue: 0.04, alpha: 1.0)
                    : NSColor(srgbRed: 0.19, green: 0.82, blue: 0.35, alpha: 1.0))
            items.append(BarMetricItem(
                shortLetter: "T",
                shortTitle: "TMP",
                valueText: hasT ? String(format: "%2d°", tInt) : "--°",
                compactPair: hasT ? String(format: "%2d°C", tInt) : "--°C",
                inlineText: hasT ? String(format: "%2d°C", tInt) : "--°C",
                ratio: norm,
                color: tCol
            ))
        }
        if showPower {
            let activeSec = showSessionPower ? powerStats.session.screenOnSeconds : powerStats.today.screenOnSeconds
            let activePct = showSessionPower ? powerStats.session.usedPercent : powerStats.today.usedPercent
            let durShort  = Self.formatCompactScreenDuration(activeSec)
            let bPct      = snap.hasBattery ? snap.batteryPercent : 100
            let bCol: NSColor = (!snap.isCharging && bPct < 15)
                ? NSColor(srgbRed: 1.0, green: 0.27, blue: 0.23, alpha: 1.0)
                : ((!snap.isCharging && bPct < 25)
                    ? NSColor(srgbRed: 1.0, green: 0.62, blue: 0.04, alpha: 1.0)
                    : NSColor(srgbRed: 0.19, green: 0.82, blue: 0.35, alpha: 1.0))

            if snap.hasBattery {
                let valStr = activePct >= 0.05 ? String(format: "-%.1f%%", activePct) : "0%"
                items.append(BarMetricItem(
                    shortLetter: "B",
                    shortTitle: durShort,
                    valueText: valStr,
                    compactPair: "B\(valStr)",
                    inlineText: "\(durShort) \(valStr)",
                    ratio: max(0.0, min(1.0, Double(bPct) / 100.0)),
                    color: bCol
                ))
            } else {
                let wattsText = snap.systemPowerWatts >= 0 ? String(format: "%.0fW", snap.systemPowerWatts) : "--W"
                items.append(BarMetricItem(
                    shortLetter: "P",
                    shortTitle: durShort,
                    valueText: wattsText,
                    compactPair: wattsText,
                    inlineText: "\(durShort) \(wattsText)",
                    ratio: max(0.05, min(1.0, snap.systemPowerWatts / 60.0)),
                    color: bCol
                ))
            }
        }

        return items
    }

    private func updateStatusBar(with snap: SystemSnapshot) {
        statusCanvas.items = activeBarItems(from: snap)
        statusCanvas.graphMode = graphMode
        statusCanvas.showPercent = showPercent
        statusCanvas.compactRows = compactRows
        statusCanvas.coloredGraph = coloredGraph

        let reqW = statusCanvas.measureRequiredWidth()
        if abs(statusItem.length - reqW) > 0.5 {
            statusItem.length = reqW
            if let btn = statusItem.button {
                statusCanvas.frame = btn.bounds
            }
        }
        statusCanvas.needsDisplay = true
    }

    private func updatePopoverCards(with snap: SystemSnapshot) {
        let gib = 1073741824.0
        let gb  = 1_000_000_000.0

        var brandTuple = snap.cpuBrand
        let cpuBrand = withUnsafePointer(to: &brandTuple) {
            $0.withMemoryRebound(to: CChar.self, capacity: 96) { String(cString: $0) }
        }

        cpuView.title = "CPU · \(cpuBrand)"
        cpuView.primaryValue = String(format: "%.1f%%", snap.cpuTotalPercent)
        cpuView.progress = snap.cpuTotalPercent / 100.0
        cpuView.accentColor = loadColor(snap.cpuTotalPercent)
        let coreDesc = (snap.pCores > 0 && snap.eCores > 0)
            ? "\(snap.totalCores)核 (\(snap.pCores)P+\(snap.eCores)E)"
            : "\(snap.totalCores)核"
        cpuView.subtitle = String(
            format: "用户 %.1f%% · 系统 %.1f%% · %@",
            snap.cpuUserPercent, snap.cpuSysPercent, coreDesc
        )
        cpuView.needsDisplay = true

        gpuView.title = "GPU · 图形处理器"
        gpuView.primaryValue = String(format: "%.0f%%", snap.gpuUtilPercent)
        gpuView.progress = snap.gpuUtilPercent / 100.0
        gpuView.accentColor = loadColor(snap.gpuUtilPercent)
        let vramMB = Double(snap.gpuInUseBytes) / 1_048_576.0
        gpuView.subtitle = String(
            format: "渲染 %.0f%% · 贴片 %.0f%% · 显存 %.0f MB",
            snap.gpuRenderPercent, snap.gpuTilerPercent, vramMB
        )
        gpuView.needsDisplay = true

        let ramUsedGiB  = Double(snap.ramUsedBytes) / gib
        let ramTotalGiB = Double(snap.totalRAMBytes) / gib
        let appGiB      = Double(snap.ramAppBytes) / gib
        let wiredGiB    = Double(snap.ramWiredBytes) / gib
        let compGiB     = Double(snap.ramCompressedBytes) / gib

        ramView.title = "RAM · 统一内存"
        ramView.primaryValue = String(format: "%.1f / %.0f GB (%.0f%%)", ramUsedGiB, ramTotalGiB, snap.ramPercent)
        ramView.progress = snap.ramPercent / 100.0
        ramView.accentColor = loadColor(snap.ramPercent)
        ramView.subtitle = String(
            format: "应用 %.1fG · 联动 %.1fG · 压缩 %.1fG",
            appGiB, wiredGiB, compGiB
        )
        ramView.needsDisplay = true

        let diskUsedBytes = diskTotalBytes > diskAvailBytes ? (diskTotalBytes - diskAvailBytes) : 0
        let diskUsedGB    = Double(diskUsedBytes) / gb
        let diskTotalGB   = Double(diskTotalBytes) / gb
        let diskAvailGB   = Double(diskAvailBytes) / gb
        let diskPct       = diskTotalBytes > 0 ? (Double(diskUsedBytes) * 100.0 / Double(diskTotalBytes)) : 0.0

        romView.title = "ROM · 内置存储"
        romView.primaryValue = String(format: "%.0f / %.0f GB (%.0f%%)", diskUsedGB, diskTotalGB, diskPct)
        romView.progress = diskPct / 100.0
        romView.accentColor = loadColor(diskPct)
        romView.subtitle = String(format: "可用空间 %.1f GB · APFS 数据卷", diskAvailGB)
        romView.needsDisplay = true

        tempView.title = "温度 · 硬件传感器"
        if snap.cpuTempAvg > 0 {
            tempView.primaryValue = String(format: "%.1f°C", snap.cpuTempAvg)
            tempView.progress = (snap.cpuTempAvg - 25.0) / 75.0
            tempView.accentColor = tempColor(snap.cpuTempAvg)

            var tParts: [String] = []
            tParts.append(String(format: "峰值 %.0f°", snap.cpuTempMax))
            if snap.gpuTempAvg > 0  { tParts.append(String(format: "GPU %.0f°", snap.gpuTempAvg)) }
            if snap.ssdTemp > 0     { tParts.append(String(format: "SSD %.0f°", snap.ssdTemp)) }
            if snap.batteryTemp > 0 { tParts.append(String(format: "电池 %.0f°", snap.batteryTemp)) }
            tempView.subtitle = tParts.joined(separator: " · ")
        } else {
            tempView.primaryValue = "--°C"
            tempView.progress = 0
            tempView.accentColor = .secondaryLabelColor
            tempView.subtitle = "未读取到温度传感器"
        }
        tempView.needsDisplay = true

        // 6. Screen-On Time & Power/Battery Consumption Card
        let activeSec = showSessionPower ? powerStats.session.screenOnSeconds : powerStats.today.screenOnSeconds
        let activePct = showSessionPower ? powerStats.session.usedPercent : powerStats.today.usedPercent
        let activeWh  = showSessionPower ? powerStats.session.energyWh    : powerStats.today.energyWh
        let durText   = Self.formatScreenDuration(activeSec)

        powerView.title = "亮屏与耗电"
        powerView.actionHint = showSessionPower ? "⇄ 计次" : "⇄ 今日"
        if snap.hasBattery {
            let usedStr = String(format: "耗 %.1f%%", activePct)
            powerView.primaryValue = "\(durText) · \(usedStr)"
            powerView.progress = Double(snap.batteryPercent) / 100.0
            if !snap.isCharging && snap.batteryPercent < 12 {
                powerView.accentColor = .systemRed
            } else if !snap.isCharging && snap.batteryPercent < 22 {
                powerView.accentColor = .systemOrange
            } else {
                powerView.accentColor = .systemGreen
            }

            var pParts: [String] = []
            if snap.isCharging {
                pParts.append("充电中⚡\(snap.batteryPercent)%")
            } else if snap.isExternalPower {
                pParts.append("外接电源⚡\(snap.batteryPercent)%")
            } else {
                pParts.append("电量 \(snap.batteryPercent)%")
            }
            if snap.systemPowerWatts > 0.05 {
                pParts.append(String(format: "功耗 %.1fW", snap.systemPowerWatts))
            }
            if snap.systemPowerWatts < 0 { pParts.append("功耗不可用") }
            pParts.append(String(format: "累计 %.1f Wh", activeWh))
            powerView.subtitle = pParts.joined(separator: " · ")
        } else {
            powerView.primaryValue = String(format: "%@ · %.1f Wh", durText, activeWh)
            powerView.progress = max(0.04, min(1.0, snap.systemPowerWatts / 60.0))
            powerView.accentColor = .systemGreen
            if snap.systemPowerWatts > 0.05 {
                powerView.subtitle = String(format: "外接电源 · 实时整机 %.1fW · 累计耗能 %.1f Wh", snap.systemPowerWatts, activeWh)
            } else {
                powerView.subtitle = String(format: "功耗不可用 · 累计耗能 %.1f Wh", activeWh)
            }
        }
        powerView.needsDisplay = true
    }

    // MARK: - Inline Interactive Control Handlers & Notch Safety

    private func isOccludedByNotch() -> Bool {
        guard let win = statusItem.button?.window else { return false }
        if !win.occlusionState.contains(.visible) { return true }
        if let screen = win.screen ?? NSScreen.main {
            if #available(macOS 12.0, *), let rightArea = screen.auxiliaryTopRightArea, rightArea.width > 0 {
                if win.frame.minX < rightArea.minX - 2.0 {
                    return true
                }
            }
        }
        return false
    }

    private func checkNotchAfterChange(fallback: @escaping () -> Void) {
        tipLabel.stringValue = ""
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self = self else { return }
            if self.isOccludedByNotch() {
                if !self.compactRows {
                    self.compactRows = true
                    self.syncControls()
                    self.tipLabel.stringValue = "宽度触碰刘海，已自动切换双排紧凑"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                        guard let self = self else { return }
                        if self.isOccludedByNotch() {
                            fallback()
                            self.syncControls()
                            self.tipLabel.stringValue = "菜单栏已满，请先减少勾选项目"
                        }
                    }
                } else {
                    fallback()
                    self.syncControls()
                    self.tipLabel.stringValue = "菜单栏已满，请先减少勾选项目"
                }
            }
        }
    }

    @objc private func onToggleCPU() {
        let prev = showCPU
        showCPU = chkCPU.isOn
        if showCPU { checkNotchAfterChange { self.showCPU = prev } }
    }

    @objc private func onToggleGPU() {
        let prev = showGPU
        showGPU = chkGPU.isOn
        if showGPU { checkNotchAfterChange { self.showGPU = prev } }
    }

    @objc private func onToggleRAM() {
        let prev = showRAM
        showRAM = chkRAM.isOn
        if showRAM { checkNotchAfterChange { self.showRAM = prev } }
    }

    @objc private func onToggleROM() {
        let prev = showROM
        let next = chkROM.isOn
        if next { pollDiskSpace() }
        showROM = next
        if showROM { checkNotchAfterChange { self.showROM = prev } }
    }

    @objc private func onToggleTemp() {
        let prev = showTemp
        showTemp = chkTemp.isOn
        if showTemp { checkNotchAfterChange { self.showTemp = prev } }
    }

    @objc private func onTogglePower() {
        let prev = showPower
        showPower = chkPower.isOn
        if showPower { checkNotchAfterChange { self.showPower = prev } }
    }

    @objc private func onChangeMode() {
        let prev = graphMode
        graphMode = GraphMode(rawValue: segMode.selectedSegment) ?? .bar
        syncControls()
        checkNotchAfterChange { self.graphMode = prev }
    }

    @objc private func onChangeLayout() {
        let prev = compactRows
        compactRows = (segLayout.selectedSegment == 1)
        if !compactRows {
            checkNotchAfterChange { self.compactRows = prev }
        } else {
            tipLabel.stringValue = ""
        }
    }

    @objc private func onTogglePercent() {
        let prev = showPercent
        showPercent = chkPercent.isOn
        if showPercent { checkNotchAfterChange { self.showPercent = prev } }
    }

    @objc private func onToggleColor() {
        coloredGraph = chkColor.isOn
    }

    @objc private func onChangeRate() {
        switch segRate.selectedSegment {
        case 0: intervalSec = 1.0
        case 1: intervalSec = 2.0
        default: intervalSec = 5.0
        }
    }

    private var launchAgentPath: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return "\(home)/Library/LaunchAgents/com.local.LiteMon.plist"
    }

    @objc private func onToggleLogin() {
        let fm = FileManager.default
        if fm.fileExists(atPath: launchAgentPath) {
            try? fm.removeItem(atPath: launchAgentPath)
        } else if let execPath = Bundle.main.executablePath {
            let dir = (launchAgentPath as NSString).deletingLastPathComponent
            try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
            let plist: [String: Any] = [
                "Label": "com.local.LiteMon",
                "ProgramArguments": [execPath],
                "RunAtLoad": true,
                "ProcessType": "Interactive"
            ]
            let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try? data?.write(to: URL(fileURLWithPath: launchAgentPath))
        }
        syncControls()
    }

    @objc private func openActivityMonitor() {
        popover.performClose(nil)
        let url = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        NSWorkspace.shared.open(url)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

// MARK: - Entry Point

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
