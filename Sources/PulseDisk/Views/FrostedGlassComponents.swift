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
            ? Color(red: 0.08, green: 0.10, blue: 0.12).opacity(0.42)
            : Color.white.opacity(0.46)
    }

    var headerTint: Color {
        isDark
            ? Color(red: 0.09, green: 0.11, blue: 0.13).opacity(0.44)
            : Color.white.opacity(0.52)
    }

    var stageBase: Color {
        isDark
            ? Color(red: 0.05, green: 0.07, blue: 0.09).opacity(0.58)
            : Color(red: 0.92, green: 0.95, blue: 0.97).opacity(0.46)
    }

    var elevatedCardFill: Color {
        isDark
            ? Color(red: 0.11, green: 0.13, blue: 0.16).opacity(0.46)
            : Color.white.opacity(0.56)
    }

    var flatCardFill: Color {
        isDark
            ? Color.white.opacity(0.055)
            : Color.white.opacity(0.42)
    }

    var flatCardBorder: Color {
        isDark
            ? Color.white.opacity(0.14)
            : Color.white.opacity(0.75)
    }

    var subtleTrackFill: Color {
        isDark
            ? Color.white.opacity(0.09)
            : Color.black.opacity(0.065)
    }

    var activeSegmentFill: Color {
        isDark
            ? Color.white.opacity(0.18)
            : Color.white.opacity(0.88)
    }

    var hairline: Color {
        isDark
            ? Color.white.opacity(0.11)
            : Color.black.opacity(0.08)
    }

    var sectionHeaderText: Color {
        isDark
            ? Color.white.opacity(0.50)
            : Color.black.opacity(0.48)
    }

    var primaryText: Color {
        isDark
            ? Color.white.opacity(0.95)
            : Color(red: 0.09, green: 0.11, blue: 0.14)
    }

    var secondaryText: Color {
        isDark
            ? Color.white.opacity(0.62)
            : Color.black.opacity(0.56)
    }
}

// MARK: - Centered 2-Stack NAND Flash IC + Compact Pulse Logo Mark (Vibrant Orange Gradation)

struct PulseDiskLogoMark: View {
    var size: CGFloat = 28

    var body: some View {
        let corner = size * 0.225
        let chipW = size * 0.48
        let chipH = size * 0.42
        let stepY = size * 0.068

        ZStack {
            // Vibrant Vermilion-Orange -> Tangerine-Amber Square Squircle
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.90, green: 0.25, blue: 0.11),
                            Color(red: 0.95, green: 0.42, blue: 0.12),
                            Color(red: 0.97, green: 0.58, blue: 0.14)
                        ],
                        startPoint: .bottomLeading,
                        endPoint: .topTrailing
                    )
                )

            // Subtle 45-degree diagonal depth shadow cast down-left
            LinearGradient(
                colors: [Color(red: 0.58, green: 0.12, blue: 0.03).opacity(0.32), Color.clear],
                startPoint: .center,
                endPoint: .bottomLeading
            )
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))

            // 2 Centered Stacked NAND Flash IC Chips with Left/Right Metallic Leads
            ZStack {
                // Bottom NAND Chip + Pins
                nandChipLayer(chipW: chipW, chipH: chipH, isTop: false)
                    .offset(y: stepY * 0.75)

                // Top NAND Chip + Pins + Pin-1 Dot
                nandChipLayer(chipW: chipW, chipH: chipH, isTop: true)
                    .offset(y: -stepY * 0.65)
                    .shadow(color: Color(red: 0.42, green: 0.10, blue: 0.03).opacity(0.24), radius: size * 0.04, y: size * 0.02)

                // Compact proportional vermilion-orange heartbeat pulse centered inside top NAND chip
                Canvas { context, canvasSize in
                    let w = canvasSize.width
                    let h = canvasSize.height
                    let midY = h * 0.48
                    let left = w * 0.17
                    let span = w * 0.66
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
                        with: .color(Color(red: 0.92, green: 0.33, blue: 0.12)),
                        style: StrokeStyle(lineWidth: max(1.4, size * 0.046), lineCap: .round, lineJoin: .round)
                    )
                }
                .frame(width: chipW, height: chipH)
                .offset(y: -stepY * 0.65)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8)
        )
        .frame(width: size, height: size)
        .shadow(color: Color(red: 0.92, green: 0.35, blue: 0.12).opacity(0.32), radius: size * 0.12, y: size * 0.05)
    }

    private func nandChipLayer(chipW: CGFloat, chipH: CGFloat, isTop: Bool) -> some View {
        let pinW = max(1.6, size * 0.055)
        let pinH = max(1.2, size * 0.036)
        return ZStack {
            // Left & Right TSOP IC Leads
            HStack {
                VStack(spacing: chipH * 0.11) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: pinH * 0.35)
                            .fill(Color.white.opacity(isTop ? 0.92 : 0.55))
                            .frame(width: pinW, height: pinH)
                    }
                }
                Spacer(minLength: 0)
                VStack(spacing: chipH * 0.11) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: pinH * 0.35)
                            .fill(Color.white.opacity(isTop ? 0.92 : 0.55))
                            .frame(width: pinW, height: pinH)
                    }
                }
            }
            .frame(width: chipW + pinW * 1.45, height: chipH * 0.78)

            // Chip Package Body
            RoundedRectangle(cornerRadius: chipH * 0.16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: isTop
                            ? [Color.white, Color(red: 0.90, green: 0.91, blue: 0.93)]
                            : [Color(red: 0.87, green: 0.88, blue: 0.90), Color(red: 0.74, green: 0.76, blue: 0.80)],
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
    var cornerRadius: CGFloat = 16
    var material: NSVisualEffectView.Material = .hudWindow
    var tintOpacity: Double? = nil

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let fillAlpha = tintOpacity ?? (isDark ? 0.34 : 0.56)
        content
            .background(
                ZStack {
                    VisualEffectSurface(material: material, blendingMode: .withinWindow)
                    (isDark
                        ? Color(red: 0.10, green: 0.12, blue: 0.15).opacity(fillAlpha)
                        : Color.white.opacity(fillAlpha))
                    // Specular top-edge liquid sheen
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isDark ? 0.10 : 0.45),
                            Color.white.opacity(0.0)
                        ],
                        startPoint: .top,
                        endPoint: .center
                    )
                }
                .clipShape(shape)
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isDark ? 0.24 : 0.85),
                            Color.white.opacity(isDark ? 0.08 : 0.35),
                            Color.white.opacity(isDark ? 0.12 : 0.55)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
            .shadow(color: Color.black.opacity(isDark ? 0.28 : 0.08), radius: 14, y: 5)
    }
}

struct LiquidGlassModifier: ViewModifier {
    let isDark: Bool
    var cornerRadius: CGFloat = 999

    func body(content: Content) -> some View {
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

extension View {
    func liquidGlass(isDark: Bool, cornerRadius: CGFloat = 999) -> some View {
        modifier(LiquidGlassModifier(isDark: isDark, cornerRadius: cornerRadius))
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
                        .frame(width: 15, height: 15)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(iconColor ?? (isSelected ? theme.signalMint : theme.secondaryText))
                        .frame(width: 17)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                        .foregroundColor(isSelected ? theme.primaryText : theme.primaryText.opacity(0.86))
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
                            Capsule().fill((badgeColor ?? theme.signalMint).opacity(theme.isDark ? 0.18 : 0.14))
                        )
                } else if let shortcut {
                    Text(shortcut)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.secondaryText.opacity(0.72))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, subtitle == nil ? 7.5 : 8.5)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        isSelected
                            ? (theme.isDark ? Color.white.opacity(0.13) : Color.white.opacity(0.76))
                            : (hoverBox.isHovered
                                ? (theme.isDark ? Color.white.opacity(0.06) : Color.white.opacity(0.40))
                                : Color.clear)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        isSelected
                            ? (theme.isDark ? Color.white.opacity(0.20) : Color.white.opacity(0.90))
                            : Color.clear,
                        lineWidth: 1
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

// MARK: - Machined Metallic-Bezel Disk Speedometer Gauge (Blackmagic-Style Reference)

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

        VStack(spacing: 6) {
            ZStack {
                // Machined Chrome-to-Gunmetal Outer Bezel
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.56, green: 0.58, blue: 0.61),
                                Color(red: 0.24, green: 0.25, blue: 0.28),
                                Color(red: 0.44, green: 0.46, blue: 0.50)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 196, height: 196)
                    .shadow(color: Color.black.opacity(theme.isDark ? 0.55 : 0.24), radius: 10, y: 4)

                // Inner Recessed Matte-Black Dial Face
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.16, green: 0.17, blue: 0.19),
                                Color(red: 0.08, green: 0.085, blue: 0.10)
                            ],
                            center: .center,
                            startRadius: 8,
                            endRadius: 94
                        )
                    )
                    .frame(width: 184, height: 184)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.black.opacity(0.85), lineWidth: 2)
                    )

                // Precision Dial Arc, Redline Zone, Radial Ticks & Cyan Needle
                Canvas { context, size in
                    let cx = size.width * 0.5
                    let cy = size.height * 0.50
                    let radius = min(size.width, size.height) * 0.415
                    let startDeg: Double = 135
                    let totalSweep: Double = 270
                    let redlineStartDeg: Double = startDeg + totalSweep * 0.78
                    let endDeg = startDeg + totalSweep

                    // Main silver-white outer scale arc
                    var mainArc = Path()
                    mainArc.addArc(
                        center: CGPoint(x: cx, y: cy),
                        radius: radius,
                        startAngle: .degrees(startDeg),
                        endAngle: .degrees(redlineStartDeg),
                        clockwise: false
                    )
                    context.stroke(
                        mainArc,
                        with: .color(Color.white.opacity(0.52)),
                        style: StrokeStyle(lineWidth: 2.0, lineCap: .butt)
                    )

                    // Redline zone arc (top-right end of scale)
                    var redArc = Path()
                    redArc.addArc(
                        center: CGPoint(x: cx, y: cy),
                        radius: radius,
                        startAngle: .degrees(redlineStartDeg),
                        endAngle: .degrees(endDeg),
                        clockwise: false
                    )
                    context.stroke(
                        redArc,
                        with: .color(Color(red: 0.90, green: 0.24, blue: 0.18)),
                        style: StrokeStyle(lineWidth: 2.4, lineCap: .butt)
                    )

                    // Major & Redline radial ticks
                    let majorTicks = 8
                    for i in 0...majorTicks {
                        let frac = Double(i) / Double(majorTicks)
                        let deg = startDeg + totalSweep * frac
                        let rad = deg * .pi / 180.0
                        let isRed = deg >= redlineStartDeg - 1
                        let rOuter = radius
                        let rInner = radius - 11
                        var tick = Path()
                        tick.move(to: CGPoint(x: cx + cos(rad) * rInner, y: cy + sin(rad) * rInner))
                        tick.addLine(to: CGPoint(x: cx + cos(rad) * rOuter, y: cy + sin(rad) * rOuter))
                        context.stroke(
                            tick,
                            with: .color(isRed ? Color(red: 0.90, green: 0.24, blue: 0.18) : Color.white.opacity(0.62)),
                            lineWidth: 1.8
                        )
                    }

                    // Extra fine redline ticks inside red zone
                    for step in 1...3 {
                        let frac = 0.78 + (0.22 * Double(step) / 4.0)
                        let deg = startDeg + totalSweep * frac
                        let rad = deg * .pi / 180.0
                        var tick = Path()
                        tick.move(to: CGPoint(x: cx + cos(rad) * (radius - 9), y: cy + sin(rad) * (radius - 9)))
                        tick.addLine(to: CGPoint(x: cx + cos(rad) * radius, y: cy + sin(rad) * radius))
                        context.stroke(
                            tick,
                            with: .color(Color(red: 0.90, green: 0.24, blue: 0.18)),
                            lineWidth: 1.5
                        )
                    }

                    // Cyan-Blue Sweeping Pointer Needle (Exact Reference Aesthetic)
                    let needleDeg = startDeg + totalSweep * clamped
                    let needleRad = needleDeg * .pi / 180.0
                    let perpRad = needleRad + .pi / 2.0
                    let tipR = radius - 4
                    let tailR: CGFloat = 11
                    let baseHalfW: CGFloat = 3.6
                    let tipHalfW: CGFloat = 1.0

                    let tipX = cx + cos(needleRad) * tipR
                    let tipY = cy + sin(needleRad) * tipR
                    let tailX = cx - cos(needleRad) * tailR
                    let tailY = cy - sin(needleRad) * tailR

                    var needlePoly = Path()
                    needlePoly.move(to: CGPoint(x: tailX + cos(perpRad) * baseHalfW, y: tailY + sin(perpRad) * baseHalfW))
                    needlePoly.addLine(to: CGPoint(x: tipX + cos(perpRad) * tipHalfW, y: tipY + sin(perpRad) * tipHalfW))
                    needlePoly.addLine(to: CGPoint(x: tipX - cos(perpRad) * tipHalfW, y: tipY - sin(perpRad) * tipHalfW))
                    needlePoly.addLine(to: CGPoint(x: tailX - cos(perpRad) * baseHalfW, y: tailY - sin(perpRad) * baseHalfW))
                    needlePoly.closeSubpath()

                    context.fill(
                        needlePoly,
                        with: .color(Color(red: 0.04, green: 0.74, blue: 1.00))
                    )

                    // Center metallic hub cap
                    let hubOuter = CGRect(x: cx - 7, y: cy - 7, width: 14, height: 14)
                    context.fill(Path(ellipseIn: hubOuter), with: .color(Color(red: 0.22, green: 0.24, blue: 0.28)))
                    let hubInner = CGRect(x: cx - 4, y: cy - 4, width: 8, height: 8)
                    context.fill(Path(ellipseIn: hubInner), with: .color(Color(red: 0.04, green: 0.74, blue: 1.00)))
                }
                .frame(width: 184, height: 184)
                .shadow(color: isActive ? Color(red: 0.04, green: 0.74, blue: 1.00).opacity(0.35) : .clear, radius: 8)

                // Top Dial Title ("WRITE" / "READ")
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                    .tracking(1.2)
                    .foregroundColor(Color.white.opacity(0.86))
                    .offset(y: -36)

                // Recessed Digital Display Box ("2020.1 / MB/s")
                VStack(spacing: 1) {
                    Text(valueMBps > 0 ? String(format: "%.1f", valueMBps) : "0.0")
                        .font(.system(size: 17.5, weight: .bold, design: .monospaced))
                        .foregroundColor(valueMBps > 0 ? .white : Color.white.opacity(0.45))
                        .monospacedDigit()
                    Text("MB/s")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.62))
                }
                .frame(width: 92, height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color(red: 0.07, green: 0.075, blue: 0.09))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                )
                .offset(y: 44)
            }
            .frame(width: 198, height: 198)
        }
        .frame(maxWidth: .infinity)
    }
}
