import AppKit
import PulseDiskCore
import SwiftUI

// MARK: - Native AppKit NSVisualEffectView Wrapper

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

// MARK: - Obsidian & Signal Mint Palette (Image 1 & Image 3 Aesthetic, Adaptive Dark & Light)

struct StudioTheme {
    let isDark: Bool

    /// Signature Signal Mint (`#5CE6A0` on Dark, `#149A61` on Light for crisp readability)
    var signalMint: Color {
        isDark
            ? Color(red: 0.36, green: 0.90, blue: 0.63)
            : Color(red: 0.08, green: 0.61, blue: 0.39)
    }

    var emeraldOk: Color { signalMint }

    var brandAccent: Color {
        Color(red: 0.95, green: 0.28, blue: 0.34)
    }

    var systemBlueAccent: Color {
        isDark
            ? Color(red: 0.22, green: 0.66, blue: 1.00)
            : Color(red: 0.04, green: 0.48, blue: 0.92)
    }

    var amberWarn: Color {
        isDark
            ? Color(red: 0.98, green: 0.72, blue: 0.22)
            : Color(red: 0.84, green: 0.52, blue: 0.04)
    }

    var orangePreFail: Color {
        Color(red: 0.98, green: 0.44, blue: 0.18)
    }

    func tierColor(_ tier: HealthTier) -> Color {
        switch tier {
        case .ok: return signalMint
        case .warning: return amberWarn
        case .preFail: return orangePreFail
        case .failed: return brandAccent
        case .unknown: return systemBlueAccent
        }
    }

    var leftRailTint: Color {
        isDark
            ? Color(red: 0.072, green: 0.082, blue: 0.092).opacity(0.96)
            : Color(red: 0.955, green: 0.962, blue: 0.968).opacity(0.95)
    }

    var headerTint: Color {
        isDark
            ? Color(red: 0.082, green: 0.094, blue: 0.105).opacity(0.95)
            : Color(red: 0.972, green: 0.976, blue: 0.980).opacity(0.95)
    }

    var stageBase: Color {
        isDark
            ? Color(red: 0.058, green: 0.068, blue: 0.076)
            : Color(red: 0.942, green: 0.948, blue: 0.955)
    }

    var elevatedCardFill: Color {
        isDark
            ? Color(red: 0.092, green: 0.106, blue: 0.118)
            : Color.white
    }

    var flatCardFill: Color {
        isDark
            ? Color.white.opacity(0.038)
            : Color.black.opacity(0.03)
    }

    var flatCardBorder: Color {
        isDark
            ? Color.white.opacity(0.075)
            : Color.black.opacity(0.075)
    }

    var subtleTrackFill: Color {
        isDark
            ? Color.white.opacity(0.07)
            : Color.black.opacity(0.055)
    }

    var activeSegmentFill: Color {
        isDark
            ? Color.white.opacity(0.14)
            : Color.white
    }

    var hairline: Color {
        isDark
            ? Color.white.opacity(0.07)
            : Color.black.opacity(0.07)
    }

    var sectionHeaderText: Color {
        isDark
            ? Color.white.opacity(0.42)
            : Color.black.opacity(0.45)
    }

    var primaryText: Color {
        isDark
            ? Color.white.opacity(0.94)
            : Color(red: 0.10, green: 0.12, blue: 0.14)
    }

    var secondaryText: Color {
        isDark
            ? Color.white.opacity(0.54)
            : Color.black.opacity(0.54)
    }
}

// MARK: - Signal Mint Stacked-NAND Pulse Vector Mark (Matches Image 1 + NAND Stack!)

struct PulseDiskLogoMark: View {
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.12, green: 0.14, blue: 0.16), Color(red: 0.06, green: 0.07, blue: 0.09)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                )

            // Stacked NAND flash chip layers
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                    .frame(width: size * 0.56, height: size * 0.42)
                    .offset(y: size * 0.08)

                RoundedRectangle(cornerRadius: size * 0.10, style: .continuous)
                    .fill(Color(red: 0.11, green: 0.13, blue: 0.15))
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.10, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
                    )
                    .frame(width: size * 0.56, height: size * 0.42)
            }

            // Signal Mint ECG Heartbeat line breaking above top of NAND stack
            Canvas { context, canvasSize in
                let w = canvasSize.width
                let h = canvasSize.height
                let midY = h * 0.54
                var path = Path()
                path.move(to: CGPoint(x: w * 0.10, y: midY))
                path.addLine(to: CGPoint(x: w * 0.30, y: midY))
                path.addLine(to: CGPoint(x: w * 0.38, y: midY - h * 0.14))
                path.addLine(to: CGPoint(x: w * 0.46, y: midY + h * 0.18))
                path.addLine(to: CGPoint(x: w * 0.56, y: midY - h * 0.30))
                path.addLine(to: CGPoint(x: w * 0.64, y: midY))
                path.addLine(to: CGPoint(x: w * 0.90, y: midY))

                let mint = Color(red: 0.36, green: 0.90, blue: 0.63)
                context.stroke(
                    path,
                    with: .color(mint),
                    style: StrokeStyle(lineWidth: max(1.6, size * 0.072), lineCap: .round, lineJoin: .round)
                )
            }
            .shadow(color: Color(red: 0.36, green: 0.90, blue: 0.63).opacity(0.55), radius: size * 0.12)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Image 3 Signature ECG Heartbeat Waveform Strip

struct HeartbeatPulseWaveform: View {
    let accent: Color

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let mid = h * 0.58

            // Subtle trailing pulse beats (fading left -> bright live beat on right, matching Image 3)
            let beatCenters: [(CGFloat, Double)] = [
                (0.14, 0.22),
                (0.36, 0.26),
                (0.52, 0.30),
                (0.68, 0.34),
                (0.88, 1.00)
            ]

            var baseline = Path()
            baseline.move(to: CGPoint(x: 0, y: mid))
            baseline.addLine(to: CGPoint(x: w, y: mid))
            context.stroke(baseline, with: .color(accent.opacity(0.18)), lineWidth: 1.2)

            for (cxFrac, opacity) in beatCenters {
                let cx = w * cxFrac
                let bw: CGFloat = min(44, w * 0.09)
                var beat = Path()
                beat.move(to: CGPoint(x: cx - bw * 0.65, y: mid))
                beat.addLine(to: CGPoint(x: cx - bw * 0.32, y: mid))
                beat.addLine(to: CGPoint(x: cx - bw * 0.18, y: mid - h * 0.20))
                beat.addLine(to: CGPoint(x: cx - bw * 0.04, y: mid + h * 0.24))
                beat.addLine(to: CGPoint(x: cx + bw * 0.10, y: mid - h * 0.42))
                beat.addLine(to: CGPoint(x: cx + bw * 0.24, y: mid + h * 0.08))
                beat.addLine(to: CGPoint(x: cx + bw * 0.38, y: mid))
                beat.addLine(to: CGPoint(x: cx + bw * 0.72, y: mid))

                context.stroke(
                    beat,
                    with: .color(accent.opacity(opacity)),
                    style: StrokeStyle(lineWidth: opacity > 0.8 ? 2.2 : 1.4, lineCap: .round, lineJoin: .round)
                )
            }
        }
        .frame(height: 36)
    }
}

// MARK: - Subtle Liquid Glass Capsule Modifier (for Toast Pills)

struct LiquidGlassModifier: ViewModifier {
    let isDark: Bool
    var cornerRadius: CGFloat = 999

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(
                ZStack {
                    VisualEffectSurface(material: .hudWindow, blendingMode: .withinWindow)
                    (isDark ? Color.black.opacity(0.35) : Color.white.opacity(0.75))
                }
                .clipShape(shape)
            )
            .overlay(shape.strokeBorder(Color.white.opacity(isDark ? 0.18 : 0.65), lineWidth: 1))
            .shadow(color: Color.black.opacity(isDark ? 0.35 : 0.12), radius: 12, y: 4)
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

// MARK: - Hover-Aware Sidebar Row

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
            HStack(spacing: 9) {
                if isSpinning {
                    ProgressView()
                        .controlSize(.mini)
                        .frame(width: 15, height: 15)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(iconColor ?? (isSelected ? theme.signalMint : theme.secondaryText))
                        .frame(width: 16)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                        .foregroundColor(isSelected ? theme.primaryText : theme.primaryText.opacity(0.84))
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(theme.secondaryText)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                if let badgeText {
                    Text(badgeText)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(badgeColor ?? theme.signalMint)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule().fill((badgeColor ?? theme.signalMint).opacity(theme.isDark ? 0.16 : 0.13))
                        )
                } else if let shortcut {
                    Text(shortcut)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.secondaryText.opacity(0.68))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, subtitle == nil ? 7 : 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        isSelected
                            ? (theme.isDark ? Color.white.opacity(0.085) : Color.black.opacity(0.065))
                            : (hoverBox.isHovered
                                ? (theme.isDark ? Color.white.opacity(0.045) : Color.black.opacity(0.035))
                                : Color.clear)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isSelected ? theme.flatCardBorder : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hoverBox.isHovered = $0 }
        .pointingHandCursor()
    }
}

struct HealthStatusPill: View {
    let tier: HealthTier
    let theme: StudioTheme

    var body: some View {
        let color = theme.tierColor(tier)
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6.5, height: 6.5)
            Text(tier.shortBadge)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(Capsule().fill(color.opacity(theme.isDark ? 0.16 : 0.12)))
    }
}
