import SwiftUI
import AppKit
import MacStatsCore

enum OSVisualStyle {
    static var isLiquidGlass: Bool {
        if #available(macOS 26.0, *) {
            return true
        }
        return false
    }

    /// Backwards-compatible alias for existing callers (e.g., Settings diagnostics).
    static var isTahoeLiquidGlass: Bool {
        isLiquidGlass
    }

    static var cardCornerRadius: CGFloat {
        isLiquidGlass ? 18 : 12
    }

    static var miniTileCornerRadius: CGFloat {
        isLiquidGlass ? 12 : 8
    }

    static var controlCornerRadius: CGFloat {
        isLiquidGlass ? 10 : 7
    }

    static var cardPadding: CGFloat {
        isLiquidGlass ? 13 : 12
    }
}

enum ThermalPalette {
    static func color(forCelsius celsius: Double?) -> Color {
        guard let c = celsius, c.isFinite else { return .teal }
        switch c {
        case ..<50:
            return .teal
        case 50..<68:
            return .green
        case 68..<82:
            return .orange
        default:
            return .red
        }
    }

    static func nsColor(forCelsius celsius: Double?) -> NSColor {
        guard let c = celsius, c.isFinite else {
            return .systemTeal
        }
        switch c {
        case ..<50:
            return .systemTeal
        case 50..<68:
            return .systemGreen
        case 68..<82:
            return .systemOrange
        default:
            return .systemRed
        }
    }

    static func levelColor(_ level: ThermalLevel) -> Color {
        switch level {
        case .nominal: return .green
        case .fair: return .orange
        case .serious: return .red
        case .critical: return .red
        }
    }

    static func pressureColor(_ pressure: MemoryPressureLevel) -> Color {
        switch pressure {
        case .normal: return .green
        case .warning: return .orange
        case .critical: return .red
        }
    }

    static let cpuAccent: Color = .blue
    static let memoryAccent: Color = .indigo
    static let gpuAccent: Color = .cyan
    static let fanAccent: Color = .teal
    static let batteryAccent: Color = .green
    static let netDownAccent: Color = .blue
    static let netUpAccent: Color = .orange
    static let diskReadAccent: Color = .mint
    static let diskWriteAccent: Color = .indigo
}

struct AdaptiveGlassGroup<Content: View>: View {
    var spacing: CGFloat? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

struct AdaptiveGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat
    var tint: Color?
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let effectiveRadius = OSVisualStyle.isLiquidGlass
            ? max(cornerRadius, OSVisualStyle.cardCornerRadius)
            : cornerRadius
        let shape = RoundedRectangle(cornerRadius: effectiveRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            content
                .glassEffect(.regular, in: shape)
        } else {
            content
                .background {
                    shape.fill(
                        colorScheme == .dark
                            ? Color.white.opacity(0.065)
                            : Color.white.opacity(0.74)
                    )
                }
                .overlay {
                    shape.strokeBorder(
                        colorScheme == .dark
                            ? Color.white.opacity(0.12)
                            : Color.black.opacity(0.07),
                        lineWidth: 0.5
                    )
                }
        }
    }
}

struct AdaptivePillModifier: ViewModifier {
    var isSelected: Bool
    var accent: Color
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = Capsule(style: .continuous)
        if isSelected {
            if #available(macOS 26.0, *) {
                content
                    .glassEffect(.regular.interactive(), in: shape)
            } else {
                content
                    .background(
                        shape.fill(
                            colorScheme == .dark
                                ? Color.white.opacity(0.16)
                                : Color.white.opacity(0.90)
                        )
                    )
                    .overlay(
                        shape.strokeBorder(
                            colorScheme == .dark
                                ? Color.white.opacity(0.20)
                                : Color.black.opacity(0.08),
                            lineWidth: 0.5
                        )
                    )
            }
        } else {
            content
                .background(
                    shape.fill(
                        colorScheme == .dark
                            ? Color.white.opacity(0.05)
                            : Color.black.opacity(0.04)
                    )
                )
        }
    }
}

struct AdaptiveHeaderButtonModifier: ViewModifier {
    var isCapsule: Bool

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            if isCapsule {
                content
                    .glassEffect(.regular.interactive(), in: Capsule(style: .continuous))
            } else {
                content
                    .glassEffect(.regular.interactive(), in: Circle())
            }
        } else {
            if isCapsule {
                content
                    .background(Color.primary.opacity(0.08), in: Capsule(style: .continuous))
            } else {
                content
                    .background(Color.primary.opacity(0.08), in: Circle())
            }
        }
    }
}

extension View {
    func adaptiveGlassCard(cornerRadius: CGFloat = OSVisualStyle.cardCornerRadius, tint: Color? = nil) -> some View {
        modifier(AdaptiveGlassCardModifier(cornerRadius: cornerRadius, tint: tint))
    }

    func adaptivePill(isSelected: Bool, accent: Color = .accentColor) -> some View {
        modifier(AdaptivePillModifier(isSelected: isSelected, accent: accent))
    }

    func adaptiveHeaderControl(isCapsule: Bool = false) -> some View {
        modifier(AdaptiveHeaderButtonModifier(isCapsule: isCapsule))
    }

    func adaptivePopoverBackdrop() -> some View {
        // The native NSMenu backdrop owns the frosted/Liquid Glass chrome across macOS versions.
        self.background(Color.clear)
    }
}
