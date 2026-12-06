import AppKit
import PulseDiskCore
import SwiftUI

// MARK: - Native AppKit NSVisualEffectView Wrapper (Global Liquid Glass Foundation)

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

// MARK: - Global Liquid Glass Palette (Adaptive Dark & Light macOS Vibrancy)

struct StudioTheme {
    let isDark: Bool

    /// Signature PulseDisk Flame Orange Main Accent (matching Vermilion-Orange -> Tangerine Icon!)
    var signalMint: Color {
        isDark
            ? Color(red: 0.97, green: 0.49, blue: 0.16)
            : Color(red: 0.88, green: 0.34, blue: 0.09)
    }

    /// Semantic Healthy / Pass Green (kept distinct for OK badges & health checkmarks)
    var emeraldOk: Color {
        isDark
            ? Color(red: 0.20, green: 0.84, blue: 0.46)
            : Color(red: 0.08, green: 0.60, blue: 0.32)
    }

    var brandAccent: Color {
        Color(red: 0.96, green: 0.28, blue: 0.34)
    }

    var systemBlueAccent: Color {
        isDark
            ? Color(red: 0.25, green: 0.68, blue: 1.00)
            : Color(red: 0.04, green: 0.48, blue: 0.94)
    }

    var amberWarn: Color {
        isDark
            ? Color(red: 0.98, green: 0.72, blue: 0.22)
            : Color(red: 0.84, green: 0.50, blue: 0.04)
    }

    var orangePreFail: Color {
        Color(red: 0.98, green: 0.44, blue: 0.18)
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
            ? Color(red: 0.11, green: 0.115, blue: 0.125).opacity(0.65)
            : Color(red: 0.945, green: 0.950, blue: 0.958).opacity(0.86)
    }

    var headerTint: Color {
        isDark
            ? Color(red: 0.12, green: 0.125, blue: 0.135).opacity(0.75)
            : Color(red: 0.968, green: 0.970, blue: 0.975).opacity(0.92)
    }

    var stageBase: Color {
        isDark
            ? Color(red: 0.095, green: 0.100, blue: 0.110).opacity(0.88)
            : Color(red: 0.962, green: 0.965, blue: 0.970).opacity(0.94)
    }

    var elevatedCardFill: Color {
        isDark
            ? Color(red: 0.145, green: 0.150, blue: 0.162).opacity(0.92)
            : Color.white
    }

    var flatCardFill: Color {
        isDark
            ? Color.white.opacity(0.05)
            : Color.black.opacity(0.03)
    }

    var flatCardBorder: Color {
        isDark
            ? Color.white.opacity(0.10)
            : Color.black.opacity(0.08)
    }

    var subtleTrackFill: Color {
        isDark
            ? Color.white.opacity(0.09)
            : Color.black.opacity(0.06)
    }

    var activeSegmentFill: Color {
        isDark
            ? Color.white.opacity(0.16)
            : Color.white
    }

    var hairline: Color {
        isDark
            ? Color.white.opacity(0.09)
            : Color.black.opacity(0.08)
    }

    var sectionHeaderText: Color {
        isDark
            ? Color.white.opacity(0.55)
            : Color.black.opacity(0.50)
    }

    var primaryText: Color {
        isDark
            ? Color.white.opacity(0.93)
            : Color(red: 0.11, green: 0.12, blue: 0.14)
    }

    var secondaryText: Color {
        isDark
            ? Color.white.opacity(0.58)
            : Color.black.opacity(0.52)
    }
}

// MARK: - Centered 2-Stack NAND Flash IC + Compact Pulse Logo Mark (Orange #EC5A1E · Plum #4B2446 · Blush)

struct PulseDiskLogoMark: View {
    var size: CGFloat = 28

    private static let cachedBundleIcon: NSImage? = {
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        return nil
    }()

    var body: some View {
        if let icon = Self.cachedBundleIcon {
            // 100% Pixel-Identical to Dock AppIcon.icns (with full gradation & 45° shadow silhouette!)
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
        } else {
            fallbackVectorMark
        }
    }

    private var fallbackVectorMark: some View {
        let corner = size * 0.225
        let chipW = size * 0.48
        let chipH = size * 0.42
        let stepY = size * 0.068

        return ZStack {
            // Vivid Red-Orange -> Bright Orange -> Golden Amber Squircle
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.89, green: 0.22, blue: 0.08),
                            Color(red: 0.95, green: 0.41, blue: 0.10),
                            Color(red: 0.99, green: 0.61, blue: 0.12)
                        ],
                        startPoint: .bottomLeading,
                        endPoint: .topTrailing
                    )
                )

            // Crisp 45-degree diagonal silhouette shadow
            Canvas { context, canvasSize in
                let w = canvasSize.width
                let h = canvasSize.height
                let cx = w * 0.5
                let cy = h * 0.5
                let topRect = CGRect(x: cx - chipW * 0.5, y: cy - chipH * 0.5 - stepY * 0.65, width: chipW, height: chipH)
                let botRect = CGRect(x: cx - chipW * 0.5, y: cy - chipH * 0.5 + stepY * 0.75, width: chipW, height: chipH)

                var p = Path()
                p.move(to: CGPoint(x: topRect.minX + chipW * 0.04, y: topRect.minY + chipH * 0.05))
                p.addLine(to: CGPoint(x: topRect.maxX - chipW * 0.04, y: topRect.minY + chipH * 0.06))
                p.addLine(to: CGPoint(x: botRect.maxX - chipW * 0.04, y: botRect.maxY - chipH * 0.06))
                p.addLine(to: CGPoint(x: botRect.maxX - w * 0.95, y: botRect.maxY + h * 0.95))
                p.addLine(to: CGPoint(x: topRect.minX - w * 0.95, y: topRect.minY + h * 0.95))
                p.closeSubpath()

                context.fill(p, with: .color(Color(red: 0.70, green: 0.14, blue: 0.04).opacity(0.38)))
            }
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))

            // 2 Centered Stacked Plum NAND Flash IC Chips with Blush Leads
            ZStack {
                // Bottom Plum NAND Chip + Pins
                nandChipLayer(chipW: chipW, chipH: chipH, isTop: false)
                    .offset(y: stepY * 0.75)

                // Top Plum NAND Chip + Pins + Warm Orange Pin-1 Dot
                nandChipLayer(chipW: chipW, chipH: chipH, isTop: true)
                    .offset(y: -stepY * 0.65)
                    .shadow(color: Color(red: 0.18, green: 0.04, blue: 0.08).opacity(0.34), radius: size * 0.04, y: size * 0.02)

                // Warm Orange Pin-1 Dot (Top-Right of Top Plum Chip)
                Circle()
                    .fill(Color(red: 0.96, green: 0.56, blue: 0.18))
                    .frame(width: max(2.2, size * 0.052), height: max(2.2, size * 0.052))
                    .offset(x: chipW * 0.30, y: -stepY * 0.65 - chipH * 0.26)

                // Compact Blush-White (#F5EDF2) Heartbeat Pulse centered inside top Plum NAND chip
                Canvas { context, canvasSize in
                    let w = canvasSize.width
                    let h = canvasSize.height
                    let midY = h * 0.50
                    let left = w * 0.16
                    let span = w * 0.68
                    var path = Path()
                    path.move(to: CGPoint(x: left, y: midY))
                    path.addLine(to: CGPoint(x: left + span * 0.24, y: midY))
                    path.addLine(to: CGPoint(x: left + span * 0.36, y: midY - h * 0.14))
                    path.addLine(to: CGPoint(x: left + span * 0.48, y: midY + h * 0.18))
                    path.addLine(to: CGPoint(x: left + span * 0.62, y: midY - h * 0.22))
                    path.addLine(to: CGPoint(x: left + span * 0.74, y: midY))
                    path.addLine(to: CGPoint(x: left + span, y: midY))

                    context.stroke(
                        path,
                        with: .color(Color(red: 0.97, green: 0.94, blue: 0.96)),
                        style: StrokeStyle(lineWidth: max(1.4, size * 0.048), lineCap: .round, lineJoin: .round)
                    )
                }
                .frame(width: chipW, height: chipH)
                .offset(y: -stepY * 0.65)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.8)
        )
        .frame(width: size, height: size)
        .shadow(color: Color(red: 0.925, green: 0.353, blue: 0.118).opacity(0.32), radius: size * 0.12, y: size * 0.05)
    }

    private func nandChipLayer(chipW: CGFloat, chipH: CGFloat, isTop: Bool) -> some View {
        let pinW = max(1.6, size * 0.055)
        let pinH = max(1.2, size * 0.036)
        let blush = Color(red: 0.96, green: 0.93, blue: 0.95)
        return ZStack {
            // Left & Right Blush TSOP IC Leads
            HStack {
                VStack(spacing: chipH * 0.11) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: pinH * 0.35)
                            .fill(blush.opacity(isTop ? 0.96 : 0.58))
                            .frame(width: pinW, height: pinH)
                    }
                }
                Spacer(minLength: 0)
                VStack(spacing: chipH * 0.11) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: pinH * 0.35)
                            .fill(blush.opacity(isTop ? 0.96 : 0.58))
                            .frame(width: pinW, height: pinH)
                    }
                }
            }
            .frame(width: chipW + pinW * 1.45, height: chipH * 0.78)

            // Plum (#4B2446) Chip Package Body
            RoundedRectangle(cornerRadius: chipH * 0.16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: isTop
                            ? [Color(red: 0.32, green: 0.16, blue: 0.30), Color(red: 0.25, green: 0.11, blue: 0.24)]
                            : [Color(red: 0.21, green: 0.09, blue: 0.20), Color(red: 0.14, green: 0.05, blue: 0.14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: chipW, height: chipH)
        }
    }
}

// MARK: - Live ECG Heartbeat Waveform Strip

struct HeartbeatPulseWaveform: View {
    let accent: Color

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let mid = h * 0.56

            let beatCenters: [(CGFloat, Double)] = [
                (0.14, 0.22),
                (0.36, 0.28),
                (0.56, 0.34),
                (0.74, 0.42),
                (0.90, 1.00)
            ]

            var baseline = Path()
            baseline.move(to: CGPoint(x: 0, y: mid))
            baseline.addLine(to: CGPoint(x: w, y: mid))
            context.stroke(baseline, with: .color(accent.opacity(0.20)), lineWidth: 1.2)

            for (cxFrac, opacity) in beatCenters {
                let cx = w * cxFrac
                let bw: CGFloat = min(40, w * 0.085)
                var beat = Path()
                beat.move(to: CGPoint(x: cx - bw * 0.65, y: mid))
                beat.addLine(to: CGPoint(x: cx - bw * 0.30, y: mid))
                beat.addLine(to: CGPoint(x: cx - bw * 0.16, y: mid - h * 0.18))
                beat.addLine(to: CGPoint(x: cx - bw * 0.02, y: mid + h * 0.22))
                beat.addLine(to: CGPoint(x: cx + bw * 0.12, y: mid - h * 0.36))
                beat.addLine(to: CGPoint(x: cx + bw * 0.24, y: mid + h * 0.08))
                beat.addLine(to: CGPoint(x: cx + bw * 0.36, y: mid))
                beat.addLine(to: CGPoint(x: cx + bw * 0.70, y: mid))

                context.stroke(
                    beat,
                    with: .color(accent.opacity(opacity)),
                    style: StrokeStyle(lineWidth: opacity > 0.8 ? 2.2 : 1.35, lineCap: .round, lineJoin: .round)
                )
            }
        }
        .frame(height: 32)
    }
}

// MARK: - Global Liquid Glass Surface Modifiers

struct LiquidGlassBackdrop: View {
    let isDark: Bool

    var body: some View {
        ZStack {
            VisualEffectSurface(material: .underWindowBackground, blendingMode: .behindWindow)

            // Ambient subtle refraction glow behind floating glass panels
            LinearGradient(
                colors: isDark
                    ? [
                        Color(red: 0.04, green: 0.08, blue: 0.10).opacity(0.55),
                        Color(red: 0.05, green: 0.06, blue: 0.09).opacity(0.62),
                        Color(red: 0.04, green: 0.09, blue: 0.09).opacity(0.56)
                    ]
                    : [
                        Color(red: 0.88, green: 0.94, blue: 0.95).opacity(0.45),
                        Color(red: 0.93, green: 0.95, blue: 0.98).opacity(0.40),
                        Color(red: 0.89, green: 0.96, blue: 0.94).opacity(0.44)
                    ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    Color(red: 0.95, green: 0.45, blue: 0.14).opacity(isDark ? 0.13 : 0.10),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 520
            )

            RadialGradient(
                colors: [
                    Color(red: 0.92, green: 0.30, blue: 0.11).opacity(isDark ? 0.08 : 0.06),
                    Color.clear
                ],
                center: .bottomLeading,
                startRadius: 20,
                endRadius: 480
            )
        }
        .ignoresSafeArea()
    }
}

struct LiquidGlassSurfaceModifier: ViewModifier {
    let isDark: Bool
    var cornerRadius: CGFloat = 12
    var material: NSVisualEffectView.Material = .hudWindow
    var tintOpacity: Double? = nil

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let theme = StudioTheme(isDark: isDark)
        content
            .background(
                ZStack {
                    if isDark {
                        VisualEffectSurface(material: material, blendingMode: .withinWindow)
                    }
                    theme.elevatedCardFill
                }
                .clipShape(shape)
            )
            .overlay(
                shape.strokeBorder(theme.flatCardBorder, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(isDark ? 0.18 : 0.04), radius: 6, y: 2)
    }
}

struct LiquidGlassModifier: ViewModifier {
    let isDark: Bool
    var cornerRadius: CGFloat = 999
    var tintColor: Color? = nil
    var interactive: Bool = false

    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            if let tintColor {
                if interactive {
                    content.glassEffect(.regular.tint(tintColor).interactive(), in: shape)
                } else {
                    content.glassEffect(.regular.tint(tintColor), in: shape)
                }
            } else {
                if interactive {
                    content.glassEffect(.regular.interactive(), in: shape)
                } else {
                    content.glassEffect(.regular, in: shape)
                }
            }
        } else {
            content.modifier(
                LiquidGlassSurfaceModifier(
                    isDark: isDark,
                    cornerRadius: cornerRadius,
                    material: .hudWindow,
                    tintOpacity: isDark ? 0.42 : 0.72
                )
            )
        }
    }
}

extension View {
    func liquidGlass(
        isDark: Bool,
        cornerRadius: CGFloat = 999,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        modifier(LiquidGlassModifier(isDark: isDark, cornerRadius: cornerRadius, tintColor: tint, interactive: interactive))
    }

    func liquidGlassCard(isDark: Bool, cornerRadius: CGFloat = 16) -> some View {
        modifier(LiquidGlassSurfaceModifier(isDark: isDark, cornerRadius: cornerRadius, material: .hudWindow))
    }

    func liquidGlassSidebar(isDark: Bool, cornerRadius: CGFloat = 18) -> some View {
        modifier(
            LiquidGlassSurfaceModifier(
                isDark: isDark,
                cornerRadius: cornerRadius,
                material: .sidebar,
                tintOpacity: isDark ? 0.36 : 0.48
            )
        )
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

// MARK: - Hover-Aware Apple Music Liquid Glass Sidebar Row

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
                        .tint(isSelected ? .white : theme.signalMint)
                        .frame(width: 15, height: 15)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(isSelected ? .white : (iconColor ?? theme.signalMint))
                        .frame(width: 17)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                        .foregroundColor(isSelected ? .white : theme.primaryText)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11, weight: .regular))
                            .foregroundColor(isSelected ? Color.white.opacity(0.84) : theme.secondaryText)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                if let badgeText {
                    Text(badgeText)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(isSelected ? .white : (badgeColor ?? theme.signalMint))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill(
                                isSelected
                                    ? Color.white.opacity(0.24)
                                    : (badgeColor ?? theme.signalMint).opacity(theme.isDark ? 0.16 : 0.12)
                            )
                        )
                } else if let shortcut {
                    Text(shortcut)
                        .font(.system(size: 11, weight: .regular, design: .monospaced))
                        .foregroundColor(isSelected ? Color.white.opacity(0.82) : theme.secondaryText.opacity(0.75))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, subtitle == nil ? 7 : 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        isSelected
                            ? theme.signalMint
                            : (hoverBox.isHovered
                                ? (theme.isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.045))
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
        .background(Capsule().fill(color.opacity(theme.isDark ? 0.18 : 0.13)))
    }
}

// MARK: - Clean Adaptive Apple-Native Flame Orange Disk Speedometer Gauge

private struct SpeedometerNeedleShape: Shape {
    let tipRadius: CGFloat
    let tailRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY
        let baseHalfW: CGFloat = 3.0
        let tipHalfW: CGFloat = 0.9

        // Points right (+X axis, 0°); rotated by caller around center.
        var path = Path()
        path.move(to: CGPoint(x: cx - tailRadius, y: cy - baseHalfW))
        path.addLine(to: CGPoint(x: cx + tipRadius, y: cy - tipHalfW))
        path.addLine(to: CGPoint(x: cx + tipRadius, y: cy + tipHalfW))
        path.addLine(to: CGPoint(x: cx - tailRadius, y: cy + baseHalfW))
        path.closeSubpath()
        return path
    }
}

struct DiskSpeedometerGauge: View {
    let title: String
    let valueMBps: Double
    let maxScaleMBps: Double
    let random4KMBps: Double
    let accent: Color
    let isActive: Bool
    let theme: StudioTheme

    var body: some View {
        let clamped = max(0.0, min(1.0, maxScaleMBps > 0 ? (valueMBps / maxScaleMBps) : 0.0))
        let dialSize: CGFloat = 184
        let arcDiameter: CGFloat = dialSize * 0.82
        let needleAngle = 135.0 + 270.0 * clamped
        let needleSpring = Animation.interpolatingSpring(stiffness: 105, damping: 16)

        VStack(spacing: 4) {
            ZStack {
                // Clean Adaptive Circular Dial Surface
                Circle()
                    .fill(theme.elevatedCardFill)
                    .frame(width: dialSize, height: dialSize)
                    .overlay(
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [accent.opacity(isActive ? (theme.isDark ? 0.12 : 0.07) : 0.0), .clear],
                                    center: .center,
                                    startRadius: 12,
                                    endRadius: dialSize * 0.50
                                )
                            )
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(theme.flatCardBorder, lineWidth: 1.4)
                    )
                    .shadow(
                        color: isActive ? accent.opacity(theme.isDark ? 0.34 : 0.22) : Color.black.opacity(theme.isDark ? 0.24 : 0.06),
                        radius: isActive ? 14 : 8,
                        y: 2
                    )
                    .animation(.easeInOut(duration: 0.22), value: isActive)

                // Crisp Illuminated Inner Ring Inside Bezel (Matches Reference Active Dial Highlight!)
                Circle()
                    .stroke(accent.opacity(isActive ? (theme.isDark ? 0.55 : 0.42) : 0.0), lineWidth: 5.5)
                    .frame(width: dialSize - 10, height: dialSize - 10)
                    .blur(radius: 4.0)
                    .animation(.easeInOut(duration: 0.22), value: isActive)

                Circle()
                    .stroke(accent.opacity(isActive ? 0.92 : 0.0), lineWidth: 2.2)
                    .frame(width: dialSize - 10, height: dialSize - 10)
                    .animation(.easeInOut(duration: 0.22), value: isActive)

                // Static Track Arc (270° sweep starting at 135°)
                Circle()
                    .trim(from: 0, to: 0.75)
                    .stroke(
                        theme.isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08),
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .frame(width: arcDiameter, height: arcDiameter)
                    .rotationEffect(.degrees(135))

                // Soft Luminous Glow Behind Active Sweep Arc
                Circle()
                    .trim(from: 0, to: clamped > 0.002 ? (0.75 * clamped) : 0)
                    .stroke(
                        accent.opacity(isActive ? 0.45 : 0.18),
                        style: StrokeStyle(lineWidth: 11, lineCap: .round)
                    )
                    .frame(width: arcDiameter, height: arcDiameter)
                    .rotationEffect(.degrees(135))
                    .blur(radius: 3.5)
                    .animation(needleSpring, value: clamped)

                // Smoothly Animated Active Sweep Arc (Native 60/120fps SwiftUI trim interpolation)
                Circle()
                    .trim(from: 0, to: clamped > 0.002 ? (0.75 * clamped) : 0)
                    .stroke(
                        accent,
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .frame(width: arcDiameter, height: arcDiameter)
                    .rotationEffect(.degrees(135))
                    .animation(needleSpring, value: clamped)

                // Crisp Radial Ticks Inside the Arc
                Canvas { context, size in
                    let cx = size.width * 0.5
                    let cy = size.height * 0.50
                    let radius = min(size.width, size.height) * 0.41
                    let startDeg: Double = 135
                    let totalSweep: Double = 270
                    let majorTicks = 8
                    for i in 0...majorTicks {
                        let frac = Double(i) / Double(majorTicks)
                        let deg = startDeg + totalSweep * frac
                        let rad = deg * .pi / 180.0
                        let rOuter = radius - 8
                        let rInner = rOuter - 7
                        var tick = Path()
                        tick.move(to: CGPoint(x: cx + cos(rad) * rInner, y: cy + sin(rad) * rInner))
                        tick.addLine(to: CGPoint(x: cx + cos(rad) * rOuter, y: cy + sin(rad) * rOuter))
                        let lit = frac <= clamped && valueMBps > 0
                        context.stroke(
                            tick,
                            with: .color(lit ? accent : (theme.isDark ? Color.white.opacity(0.24) : Color.black.opacity(0.18))),
                            lineWidth: lit ? 2.0 : 1.5
                        )
                    }
                }
                .frame(width: dialSize, height: dialSize)

                // Smoothly Animated Tapered Pointer Needle (Spring-Interpolated Rotation)
                SpeedometerNeedleShape(tipRadius: (arcDiameter * 0.5) - 10, tailRadius: 10)
                    .fill(accent)
                    .shadow(color: isActive ? accent.opacity(0.45) : .clear, radius: 3)
                    .frame(width: dialSize, height: dialSize)
                    .rotationEffect(.degrees(needleAngle), anchor: .center)
                    .animation(needleSpring, value: needleAngle)

                // Center Hub Cap
                Circle()
                    .fill(accent)
                    .frame(width: 11, height: 11)
                Circle()
                    .fill(theme.elevatedCardFill)
                    .frame(width: 5, height: 5)

                // Top Dial Label ("WRITE" / "READ") — Illuminates with Live Dot When Active
                HStack(spacing: 4) {
                    if isActive {
                        Circle()
                            .fill(accent)
                            .frame(width: 5.5, height: 5.5)
                    }
                    Text(title)
                        .font(.system(size: 12, weight: isActive ? .bold : .semibold))
                        .tracking(0.8)
                        .foregroundColor(isActive ? accent : theme.secondaryText)
                }
                .offset(y: -34)
                .animation(.easeInOut(duration: 0.2), value: isActive)

                // Clean Direct Digital Readout
                VStack(spacing: 1) {
                    speedReadoutText(valueMBps: valueMBps, theme: theme)
                    Text("MB/s")
                        .font(.system(size: 10.5, weight: .regular, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }
                .offset(y: 44)
            }
            .frame(width: 192, height: 192)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func speedReadoutText(valueMBps: Double, theme: StudioTheme) -> some View {
        let formatted = valueMBps > 0 ? String(format: "%.1f", valueMBps) : "0.0"
        if #available(macOS 14.0, *) {
            Text(formatted)
                .font(.system(size: 17, weight: .semibold, design: .monospaced))
                .foregroundColor(valueMBps > 0 ? theme.primaryText : theme.secondaryText)
                .monospacedDigit()
                .contentTransition(.numericText(value: valueMBps))
                .animation(.easeOut(duration: 0.14), value: formatted)
        } else {
            Text(formatted)
                .font(.system(size: 17, weight: .semibold, design: .monospaced))
                .foregroundColor(valueMBps > 0 ? theme.primaryText : theme.secondaryText)
                .monospacedDigit()
        }
    }
}

// MARK: - Native macOS 26 Liquid Glass Toggle (Automatic Native Fallback on macOS 13–15)

struct LiquidGlassToggle: View {
    @Binding var isOn: Bool
    let theme: StudioTheme

    var body: some View {
        Toggle("", isOn: $isOn)
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            .tint(theme.signalMint)
    }
}

// MARK: - Native macOS 26 GlassEffectContainer Wrapper (Fallback on macOS 13–15)

struct LiquidGlassToolbarGroup<Content: View>: View {
    let isDark: Bool
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    init(isDark: Bool, spacing: CGFloat = 8, @ViewBuilder content: @escaping () -> Content) {
        self.isDark = isDark
        self.spacing = spacing
        self.content = content
    }

    @ViewBuilder
    var body: some View {
        let isCapture = ProcessInfo.processInfo.arguments.contains("--capture-screenshots")
        if #available(macOS 26.0, *), !isCapture {
            GlassEffectContainer(spacing: spacing) {
                HStack(spacing: spacing) {
                    content()
                }
            }
        } else {
            HStack(spacing: spacing) {
                content()
            }
            .padding(5)
            .liquidGlass(isDark: isDark, cornerRadius: 999)
        }
    }
}

// MARK: - Native macOS 26 Liquid Glass Pill Button (Automatic Fallback on macOS 13–15)

struct LiquidGlassPillButton: View {
    let title: String
    var icon: String? = nil
    var isPrimary: Bool = false
    var isDisabled: Bool = false
    let theme: StudioTheme
    let action: () -> Void

    @StateObject private var hoverBox = HoverFlagBox()

    @ViewBuilder
    var body: some View {
        let isCapture = ProcessInfo.processInfo.arguments.contains("--capture-screenshots")
        if #available(macOS 26.0, *), !isCapture {
            if isPrimary {
                Button(action: action) {
                    HStack(spacing: 5) {
                        if let icon {
                            Image(systemName: icon)
                                .font(.system(size: 11.5, weight: .regular))
                        }
                        Text(title)
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 2)
                }
                .buttonStyle(.glassProminent)
                .tint(theme.signalMint)
                .controlSize(.regular)
                .disabled(isDisabled)
            } else {
                Button(action: action) {
                    HStack(spacing: 5) {
                        if let icon {
                            Image(systemName: icon)
                                .font(.system(size: 11.5, weight: .regular))
                        }
                        Text(title)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 2)
                }
                .buttonStyle(.glass)
                .controlSize(.regular)
                .disabled(isDisabled)
            }
        } else {
            Button(action: action) {
                HStack(spacing: 5) {
                    if let icon {
                        Image(systemName: icon)
                            .font(.system(size: 11.5, weight: .regular))
                    }
                    Text(title)
                        .font(.system(size: 12, weight: isPrimary ? .semibold : .medium))
                        .lineLimit(1)
                }
                .foregroundColor(isPrimary ? .white : theme.primaryText)
                .padding(.horizontal, 12)
                .padding(.vertical, 6.5)
                .frame(maxWidth: .infinity)
                .background(
                    Capsule().fill(
                        isPrimary
                            ? AnyShapeStyle(
                                LinearGradient(
                                    colors: [Color(red: 0.90, green: 0.28, blue: 0.11), Color(red: 0.97, green: 0.54, blue: 0.14)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            : AnyShapeStyle(
                                hoverBox.isHovered
                                    ? (theme.isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.08))
                                    : (theme.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
                            )
                    )
                )
                .overlay(
                    Capsule().strokeBorder(
                        isPrimary
                            ? Color.white.opacity(0.28)
                            : Color.white.opacity(theme.isDark ? 0.12 : 0.70),
                        lineWidth: 1
                    )
                )
            }
            .buttonStyle(.plain)
            .disabled(isDisabled)
            .onHover { hoverBox.isHovered = $0 }
            .pointingHandCursor()
        }
    }
}
