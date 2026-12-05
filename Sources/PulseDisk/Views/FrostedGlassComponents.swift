import AppKit
import PulseDiskCore
import SwiftUI

// MARK: - Native AppKit NSVisualEffectView Wrapper (Matched to Wnapper)

struct VisualEffectSurface: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    var isEmphasized: Bool = false

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = isEmphasized
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        if nsView.material != material { nsView.material = material }
        if nsView.blendingMode != blendingMode { nsView.blendingMode = blendingMode }
        if nsView.isEmphasized != isEmphasized { nsView.isEmphasized = isEmphasized }
        if nsView.state != .active { nsView.state = .active }
    }
}

// MARK: - Wnapper-Matched Adaptive Frosted & Liquid Glass Palette

struct StudioTheme {
    let isDark: Bool

    /// Signature Wnapper Apple Music coral-crimson accent (`#FA2D48`)
    var brandAccent: Color {
        Color(red: 0.98, green: 0.18, blue: 0.28)
    }

    var systemBlueAccent: Color {
        Color(red: 0.04, green: 0.52, blue: 1.00)
    }

    var emeraldOk: Color {
        Color(red: 0.13, green: 0.79, blue: 0.47)
    }

    var amberWarn: Color {
        Color(red: 0.98, green: 0.64, blue: 0.11)
    }

    var orangePreFail: Color {
        Color(red: 0.99, green: 0.42, blue: 0.14)
    }

    func tierColor(_ tier: HealthTier) -> Color {
        switch tier {
        case .ok: return emeraldOk
        case .warning: return amberWarn
        case .preFail: return orangePreFail
        case .failed: return brandAccent
        case .unknown: return systemBlueAccent
        }
    }

    var leftRailTint: Color {
        isDark
            ? Color(red: 0.11, green: 0.115, blue: 0.135).opacity(0.78)
            : Color(red: 0.982, green: 0.985, blue: 0.994).opacity(0.80)
    }

    var headerTint: Color {
        isDark
            ? Color(red: 0.12, green: 0.126, blue: 0.148).opacity(0.72)
            : Color(red: 0.980, green: 0.984, blue: 0.994).opacity(0.68)
    }

    var rightSheetTint: Color {
        isDark
            ? Color(red: 0.112, green: 0.118, blue: 0.140).opacity(0.78)
            : Color(red: 0.974, green: 0.978, blue: 0.990).opacity(0.76)
    }

    var stageBase: Color {
        isDark
            ? Color(red: 0.075, green: 0.082, blue: 0.102)
            : Color(red: 0.930, green: 0.940, blue: 0.958)
    }

    var flatCardFill: Color {
        isDark
            ? Color.white.opacity(0.050)
            : Color.white.opacity(0.74)
    }

    var elevatedCardFill: Color {
        isDark
            ? Color(red: 0.13, green: 0.14, blue: 0.17).opacity(0.86)
            : Color.white.opacity(0.88)
    }

    var flatCardBorder: Color {
        isDark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.06)
    }

    var subtleTrackFill: Color {
        isDark
            ? Color.white.opacity(0.075)
            : Color.black.opacity(0.052)
    }

    var activeSegmentFill: Color {
        isDark
            ? Color.white.opacity(0.16)
            : Color.white
    }

    var hairline: Color {
        isDark
            ? Color.white.opacity(0.075)
            : Color.black.opacity(0.065)
    }

    var sectionHeaderText: Color {
        isDark
            ? Color.white.opacity(0.44)
            : Color.black.opacity(0.44)
    }

    var primaryText: Color {
        isDark
            ? Color.white.opacity(0.93)
            : Color(red: 0.10, green: 0.11, blue: 0.13)
    }

    var secondaryText: Color {
        isDark
            ? Color.white.opacity(0.58)
            : Color.black.opacity(0.54)
    }

    var activeToolPillFill: Color {
        isDark
            ? Color.white.opacity(0.92)
            : Color(red: 0.11, green: 0.12, blue: 0.14)
    }

    var activeToolPillText: Color {
        isDark
            ? Color(red: 0.08, green: 0.09, blue: 0.11)
            : Color.white
    }
}

// MARK: - Specular Liquid Glass Capsule Modifier

struct LiquidGlassModifier: ViewModifier {
    let isDark: Bool
    var cornerRadius: CGFloat = 999

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(
                ZStack {
                    VisualEffectSurface(material: .hudWindow, blendingMode: .withinWindow)
                    LinearGradient(
                        colors: isDark
                            ? [
                                Color.white.opacity(0.15),
                                Color.white.opacity(0.06),
                                Color.white.opacity(0.11)
                            ]
                            : [
                                Color.white.opacity(0.82),
                                Color.white.opacity(0.52),
                                Color.white.opacity(0.70)
                            ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
                .clipShape(shape)
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: isDark
                            ? [
                                Color.white.opacity(0.32),
                                Color.white.opacity(0.09),
                                Color.white.opacity(0.16)
                            ]
                            : [
                                Color.white.opacity(0.96),
                                Color.white.opacity(0.45),
                                Color.white.opacity(0.75)
                            ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
            .shadow(
                color: Color.black.opacity(isDark ? 0.34 : 0.10),
                radius: 14,
                y: 4
            )
    }
}

extension View {
    func liquidGlass(isDark: Bool, cornerRadius: CGFloat = 999) -> some View {
        modifier(LiquidGlassModifier(isDark: isDark, cornerRadius: cornerRadius))
    }

    func pointingHandCursor() -> some View {
        onHover { inside in
            if inside {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
        }
    }
}

// MARK: - Hover-Aware Apple Music Left Rail Row

final class HoverFlagBox: ObservableObject {
    @Published var isHovered: Bool = false
}

struct AppleMusicRailRow: View {
    let title: String
    var subtitle: String? = nil
    let icon: String
    var iconColor: Color? = nil
    var badgeText: String? = nil
    var badgeColor: Color? = nil
    var shortcut: String? = nil
    var isSelected: Bool = false
    var isSpinning: Bool = false
    let theme: StudioTheme
    let action: () -> Void

    @StateObject private var hoverBox = HoverFlagBox()

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isSpinning {
                    ProgressView()
                        .controlSize(.mini)
                        .frame(width: 15, height: 15)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(iconColor ?? theme.primaryText.opacity(0.78))
                        .frame(width: 15)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        .foregroundColor(theme.primaryText)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(theme.secondaryText)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                if let badgeText {
                    Text(badgeText)
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(badgeColor ?? theme.secondaryText)
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill((badgeColor ?? theme.secondaryText).opacity(theme.isDark ? 0.16 : 0.12))
                        )
                } else if let shortcut {
                    Text(shortcut)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.secondaryText.opacity(0.78))
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, subtitle == nil ? 6 : 7)
            .background(
                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                    .fill(
                        isSelected
                            ? (theme.isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.068))
                            : (hoverBox.isHovered
                                ? (theme.isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                                : Color.clear)
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hoverBox.isHovered = $0 }
        .pointingHandCursor()
    }
}

// MARK: - DriveDx-Inspired Circular Ring Gauge

struct CircularMetricGauge: View {
    let title: String
    let valueText: String
    let subtitle: String
    let progress: Double // 0.0 ... 1.0
    let accent: Color
    let badge: String
    let theme: StudioTheme

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(theme.subtleTrackFill, lineWidth: 7.5)
                Circle()
                    .trim(from: 0, to: CGFloat(max(0.03, min(1.0, progress))))
                    .stroke(
                        AngularGradient(
                            colors: [accent.opacity(0.78), accent],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 7.5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))

                Text(valueText)
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .foregroundColor(theme.primaryText)
            }
            .frame(width: 58, height: 58)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                        .lineLimit(1)

                    Text(badge)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(accent)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(accent.opacity(theme.isDark ? 0.18 : 0.13)))
                }

                Text(subtitle)
                    .font(.system(size: 10.5))
                    .foregroundColor(theme.secondaryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(13)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
    }
}

struct HealthStatusPill: View {
    let tier: HealthTier
    let theme: StudioTheme

    var body: some View {
        let color = theme.tierColor(tier)
        HStack(spacing: 4.5) {
            Circle()
                .fill(color)
                .frame(width: 6.5, height: 6.5)
            Text(tier.shortBadge)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(color)
        }
        .padding(.horizontal, 7.5)
        .padding(.vertical, 3)
        .background(Capsule().fill(color.opacity(theme.isDark ? 0.16 : 0.12)))
    }
}
