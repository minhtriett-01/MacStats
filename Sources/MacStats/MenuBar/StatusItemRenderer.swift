import AppKit
import MacStatsCore

enum StatusItemRenderer {
    static let barHeight: CGFloat = 22

    private static let primaryInk = NSColor.black
    private static let secondaryInk = NSColor.black.withAlphaComponent(0.76)
    private static let trackInk = NSColor.black.withAlphaComponent(0.24)

    // Match native macOS Menu Bar Date & Time typography (SF Pro Medium + tabular numerals).
    private static let labelFont = NSFont.systemFont(ofSize: 8.0, weight: .medium)
    private static let stackedValueFont = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
    private static let inlineValueFont = NSFont.monospacedDigitSystemFont(ofSize: 13.0, weight: .medium)
    private static let networkRowFont = NSFont.monospacedDigitSystemFont(ofSize: 10.0, weight: .medium)

    /// Minimalist monochrome template fallback icon.
    /// `isDark` is intentionally unused: `isTemplate = true` lets macOS adapt automatically
    /// to pure white on dark menu bars and pure black on light menu bars.
    static func renderFallbackIcon(isDark: Bool) -> NSImage {
        let size = NSSize(width: 22, height: barHeight)
        let image = NSImage(size: size, flipped: false) { _ in
            if let sym = NSImage(systemSymbolName: "waveform.path.ecg", accessibilityDescription: "MacStats") {
                let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
                    .applying(NSImage.SymbolConfiguration(paletteColors: [primaryInk]))
                let configured = sym.withSymbolConfiguration(config) ?? sym
                let drawRect = NSRect(x: 3, y: 3.5, width: 16, height: 15)
                configured.draw(in: drawRect)
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    static func render(
        module: MetricModule,
        style: MenuBarStyle,
        snapshot: SystemSnapshot,
        unit: TemperatureUnit,
        isDark: Bool
    ) -> NSImage {
        switch module {
        case .network:
            return renderNetwork(snapshot.network, style: style)

        case .thermal:
            let tempC = snapshot.thermal.headlineTempC
            let value = MPFormat.temp(tempC, unit: unit)
            let symName = (tempC ?? 0) >= 82 ? "flame.fill" : "thermometer.medium"
            let fraction = min(1, max(0, ((tempC ?? 30) - 30) / 70.0))
            return renderModule(
                label: "TEMP",
                value: value,
                inlineText: value,
                symbol: symName,
                style: style,
                barFraction: fraction,
                minStackedWidth: 42
            )

        case .cpu:
            let pct = snapshot.cpu.totalPercent
            let value = "\(Int(pct.rounded()))%"
            let inlineText = style == .iconAndValue ? "CPU \(value)" : value
            return renderModule(
                label: "CPU",
                value: value,
                inlineText: inlineText,
                symbol: "cpu",
                style: style,
                barFraction: pct / 100.0,
                minStackedWidth: 36
            )

        case .memory:
            let pct = snapshot.memory.usedPercent
            let value = "\(Int(pct.rounded()))%"
            let inlineText = style == .iconAndValue ? "RAM \(value)" : value
            return renderModule(
                label: "RAM",
                value: value,
                inlineText: inlineText,
                symbol: "memorychip",
                style: style,
                barFraction: pct / 100.0,
                minStackedWidth: 36
            )

        case .gpu:
            let pct = snapshot.gpu.deviceUtilization
            let value = "\(Int(pct.rounded()))%"
            let inlineText = style == .iconAndValue ? "GPU \(value)" : value
            return renderModule(
                label: "GPU",
                value: value,
                inlineText: inlineText,
                symbol: "display",
                style: style,
                barFraction: pct / 100.0,
                minStackedWidth: 36
            )

        case .fan:
            let value: String
            let inlineText: String
            let fraction: Double
            if snapshot.fan.isFanless {
                value = "0"
                inlineText = style == .iconAndValue ? "Passive" : "0"
                fraction = 0
            } else if let maxFan = snapshot.fan.fans.max(by: { $0.currentRPM < $1.currentRPM }) {
                let compact = compactFanRPM(maxFan.currentRPM)
                value = compact
                inlineText = compact
                fraction = maxFan.speedPercent / 100.0
            } else {
                value = "--"
                inlineText = "--"
                fraction = 0
            }
            return renderModule(
                label: "FAN",
                value: value,
                inlineText: inlineText,
                symbol: "fanblades",
                style: style,
                barFraction: fraction,
                minStackedWidth: 36
            )

        case .battery:
            guard snapshot.battery.hasBattery else {
                return renderModule(
                    label: "BAT",
                    value: "AC",
                    inlineText: "AC",
                    symbol: "powerplug.fill",
                    style: style,
                    barFraction: 1,
                    minStackedWidth: 36
                )
            }
            let pct = Int(snapshot.battery.chargePercent.rounded())
            let symName: String
            if snapshot.battery.isCharging {
                symName = "battery.100.bolt"
            } else if pct <= 35 {
                symName = "battery.25"
            } else if pct <= 65 {
                symName = "battery.50"
            } else if pct <= 88 {
                symName = "battery.75"
            } else {
                symName = "battery.100"
            }
            let value = "\(pct)%"
            return renderModule(
                label: "BAT",
                value: value,
                inlineText: value,
                symbol: symName,
                style: style,
                barFraction: snapshot.battery.chargePercent / 100.0,
                minStackedWidth: 36
            )

        case .power:
            let watts = snapshot.power.headlineWatts
            let value = MPFormat.wattsCompact(watts)
            let fraction = min(1, max(0, abs(watts ?? 0) / 60.0))
            return renderModule(
                label: "PWR",
                value: value,
                inlineText: value,
                symbol: "bolt.fill",
                style: style,
                barFraction: fraction,
                minStackedWidth: 40
            )

        case .disk:
            let pct = snapshot.disk.primaryVolume?.usedPercent ?? 0
            let value = "\(Int(pct.rounded()))%"
            return renderModule(
                label: "SSD",
                value: value,
                inlineText: value,
                symbol: "internaldrive",
                style: style,
                barFraction: pct / 100.0,
                minStackedWidth: 36
            )
        }
    }

    private static func compactFanRPM(_ rpm: Double) -> String {
        let safe = rpm.isFinite ? max(0, rpm) : 0
        if safe >= 1000 {
            return MPFormat.rpm(safe, compact: true)
        }
        return String(format: "%.0f", safe)
    }

    private static func renderModule(
        label: String,
        value: String,
        inlineText: String,
        symbol: String,
        style: MenuBarStyle,
        barFraction: Double,
        minStackedWidth: CGFloat
    ) -> NSImage {
        if style == .stackedLabel {
            return renderStacked(label: label, value: value, minWidth: minStackedWidth)
        }
        return renderInline(
            symbol: symbol,
            text: inlineText,
            style: style,
            barFraction: barFraction
        )
    }

    private static func renderStacked(
        label: String,
        value: String,
        minWidth: CGFloat
    ) -> NSImage {
        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: labelFont,
            .foregroundColor: secondaryInk
        ]
        let valueAttrs: [NSAttributedString.Key: Any] = [
            .font: stackedValueFont,
            .foregroundColor: primaryInk
        ]

        let labelSize = (label as NSString).size(withAttributes: labelAttrs)
        let valueSize = (value as NSString).size(withAttributes: valueAttrs)
        let hPad: CGFloat = 3
        let width = max(minWidth, ceil(max(labelSize.width, valueSize.width)) + hPad * 2)
        let size = NSSize(width: width, height: barHeight)

        // Optical vertical centering using cap heights so the 2-line stack sits balanced inside 22pt.
        let lineGap: CGFloat = 2.0
        let inkHeight = labelFont.capHeight + lineGap + stackedValueFont.capHeight
        let valueBaseline = (barHeight - inkHeight) / 2
        let labelBaseline = valueBaseline + stackedValueFont.capHeight + lineGap
        let valueY = valueBaseline + stackedValueFont.descender
        let labelY = labelBaseline + labelFont.descender

        let image = NSImage(size: size, flipped: false) { _ in
            let labelX = (width - labelSize.width) / 2
            let valueX = (width - valueSize.width) / 2
            (label as NSString).draw(at: NSPoint(x: labelX, y: labelY), withAttributes: labelAttrs)
            (value as NSString).draw(at: NSPoint(x: valueX, y: valueY), withAttributes: valueAttrs)
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func renderInline(
        symbol: String,
        text: String,
        style: MenuBarStyle,
        barFraction: Double
    ) -> NSImage {
        let showIcon = (style == .iconAndValue || style == .compact)
        let showBar = (style == .valueAndBar)

        let attrs: [NSAttributedString.Key: Any] = [
            .font: inlineValueFont,
            .foregroundColor: primaryInk
        ]
        let textSize = (text as NSString).size(withAttributes: attrs)

        let hPad: CGFloat = 3
        let iconW: CGFloat = showIcon ? 16 : 0
        let iconGap: CGFloat = showIcon ? 3 : 0
        let barW: CGFloat = showBar ? 16 : 0
        let barGap: CGFloat = showBar ? 4 : 0

        let totalWidth = ceil(hPad * 2 + iconW + iconGap + ceil(textSize.width) + barGap + barW)
        let size = NSSize(width: max(22, totalWidth), height: barHeight)

        let image = NSImage(size: size, flipped: false) { _ in
            var x = hPad

            if showIcon, let sym = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) {
                let cfg = NSImage.SymbolConfiguration(pointSize: 13.0, weight: .medium)
                    .applying(NSImage.SymbolConfiguration(paletteColors: [primaryInk]))
                let img = sym.withSymbolConfiguration(cfg) ?? sym
                let symSize = img.size
                let drawH: CGFloat = 13.5
                let scale: CGFloat
                if symSize.width > 0 && symSize.height > 0 {
                    scale = min(iconW / symSize.width, drawH / symSize.height)
                } else {
                    scale = 1.0
                }
                let drawW = symSize.width > 0 ? symSize.width * scale : min(iconW, drawH)
                let actualH = symSize.height > 0 ? symSize.height * scale : drawH
                let drawRect = NSRect(
                    x: x + (iconW - drawW) / 2,
                    y: (barHeight - actualH) / 2,
                    width: drawW,
                    height: actualH
                )
                img.draw(in: drawRect)
                x += iconW + iconGap
            }

            let textBaseline = (barHeight - inlineValueFont.capHeight) / 2
            let textY = textBaseline + inlineValueFont.descender
            (text as NSString).draw(at: NSPoint(x: x, y: textY), withAttributes: attrs)
            x += ceil(textSize.width)

            if showBar {
                x += barGap
                let barH: CGFloat = 5
                let barY = (barHeight - barH) / 2
                let trackRect = NSRect(x: x, y: barY, width: barW, height: barH)
                trackInk.setFill()
                NSBezierPath(roundedRect: trackRect, xRadius: barH / 2, yRadius: barH / 2).fill()

                let clamped = barFraction.isFinite ? min(1, max(0, barFraction)) : 0
                if clamped > 0 {
                    let fillW = max(2, barW * CGFloat(clamped))
                    let fillRect = NSRect(x: x, y: barY, width: fillW, height: barH)
                    primaryInk.setFill()
                    NSBezierPath(roundedRect: fillRect, xRadius: barH / 2, yRadius: barH / 2).fill()
                }
            }

            return true
        }
        image.isTemplate = true
        return image
    }

    private static func renderNetwork(_ net: NetworkSnapshot, style: MenuBarStyle) -> NSImage {
        let upRate = MPFormat.rate(net.uploadBytesPerSec, compact: true)
        let downRate = MPFormat.rate(net.downloadBytesPerSec, compact: true)

        if style == .valueOnly {
            let single = "↓ " + downRate
            let attrs: [NSAttributedString.Key: Any] = [
                .font: inlineValueFont,
                .foregroundColor: primaryInk
            ]
            let s = (single as NSString).size(withAttributes: attrs)
            let width = max(44, ceil(s.width) + 6)
            let textBaseline = (barHeight - inlineValueFont.capHeight) / 2
            let textY = textBaseline + inlineValueFont.descender
            let image = NSImage(size: NSSize(width: width, height: barHeight), flipped: false) { _ in
                (single as NSString).draw(at: NSPoint(x: width - 3 - s.width, y: textY), withAttributes: attrs)
                return true
            }
            image.isTemplate = true
            return image
        }

        let upArrowAttrs: [NSAttributedString.Key: Any] = [.font: networkRowFont, .foregroundColor: secondaryInk]
        let downArrowAttrs: [NSAttributedString.Key: Any] = [.font: networkRowFont, .foregroundColor: primaryInk]
        let upValAttrs: [NSAttributedString.Key: Any] = [.font: networkRowFont, .foregroundColor: secondaryInk]
        let downValAttrs: [NSAttributedString.Key: Any] = [.font: networkRowFont, .foregroundColor: primaryInk]

        let arrowW = max(
            ("↑" as NSString).size(withAttributes: upArrowAttrs).width,
            ("↓" as NSString).size(withAttributes: downArrowAttrs).width
        )
        let upValSize = (upRate as NSString).size(withAttributes: upValAttrs)
        let downValSize = (downRate as NSString).size(withAttributes: downValAttrs)

        let hPad: CGFloat = 3
        let colGap: CGFloat = 3
        let minW: CGFloat = 60
        let neededW = ceil(hPad * 2 + arrowW + colGap + max(upValSize.width, downValSize.width))
        let width = max(minW, neededW)

        let lineGap: CGFloat = 1.8
        let inkHeight = networkRowFont.capHeight * 2 + lineGap
        let downBaseline = (barHeight - inkHeight) / 2
        let upBaseline = downBaseline + networkRowFont.capHeight + lineGap
        let downY = downBaseline + networkRowFont.descender
        let upY = upBaseline + networkRowFont.descender

        let image = NSImage(size: NSSize(width: width, height: barHeight), flipped: false) { _ in
            ("↑" as NSString).draw(at: NSPoint(x: hPad, y: upY), withAttributes: upArrowAttrs)
            ("↓" as NSString).draw(at: NSPoint(x: hPad, y: downY), withAttributes: downArrowAttrs)
            (upRate as NSString).draw(at: NSPoint(x: width - hPad - upValSize.width, y: upY), withAttributes: upValAttrs)
            (downRate as NSString).draw(at: NSPoint(x: width - hPad - downValSize.width, y: downY), withAttributes: downValAttrs)
            return true
        }
        image.isTemplate = true
        return image
    }
}
