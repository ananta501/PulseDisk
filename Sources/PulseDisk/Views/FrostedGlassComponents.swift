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

    /// Signature Emerald-Mint Accent
    var signalMint: Color {
        isDark
            ? Color(red: 0.24, green: 0.89, blue: 0.62)
            : Color(red: 0.04, green: 0.58, blue: 0.42)
    }

    var emeraldOk: Color { signalMint }

    var brandAccent: Color {
        Color(red: 0.96, green: 0.28, blue: 0.36)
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
        case .ok: return signalMint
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

// MARK: - Centered Square 3-NAND Stack + Compact Pulse Logo Mark

struct PulseDiskLogoMark: View {
    var size: CGFloat = 28

    var body: some View {
        let corner = size * 0.225
        let chipSize = size * 0.46
        let stepY = size * 0.072

        ZStack {
            // Vibrant Emerald-Teal -> Bright Mint Square Squircle
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.04, green: 0.56, blue: 0.44),
                            Color(red: 0.07, green: 0.72, blue: 0.55),
                            Color(red: 0.18, green: 0.84, blue: 0.62)
                        ],
                        startPoint: .bottomLeading,
                        endPoint: .topTrailing
                    )
                )

            // Subtle 45-degree diagonal depth shadow cast down-left
            LinearGradient(
                colors: [Color(red: 0.01, green: 0.25, blue: 0.20).opacity(0.28), Color.clear],
                startPoint: .center,
                endPoint: .bottomLeading
            )
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))

            // 3 Centered Square Stacked NAND Chips
            ZStack {
                // Layer 1 (Bottom NAND)
                RoundedRectangle(cornerRadius: chipSize * 0.18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.78, green: 0.88, blue: 0.86), Color(red: 0.66, green: 0.78, blue: 0.76)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: chipSize, height: chipSize)
                    .offset(y: stepY)

                // Layer 2 (Middle NAND)
                RoundedRectangle(cornerRadius: chipSize * 0.18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.89, green: 0.94, blue: 0.93), Color(red: 0.78, green: 0.86, blue: 0.84)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: chipSize, height: chipSize)
                    .shadow(color: Color.black.opacity(0.14), radius: size * 0.04, y: size * 0.02)

                // Layer 3 (Top NAND)
                RoundedRectangle(cornerRadius: chipSize * 0.18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white, Color(red: 0.90, green: 0.95, blue: 0.94)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: chipSize, height: chipSize)
                    .offset(y: -stepY)
                    .shadow(color: Color.black.opacity(0.16), radius: size * 0.04, y: size * 0.02)

                // Compact proportional heartbeat pulse centered inside top NAND chip
                Canvas { context, canvasSize in
                    let w = canvasSize.width
                    let h = canvasSize.height
                    let midY = h * 0.50
                    let left = w * 0.16
                    let span = w * 0.68
                    var path = Path()
                    path.move(to: CGPoint(x: left, y: midY))
                    path.addLine(to: CGPoint(x: left + span * 0.24, y: midY))
                    path.addLine(to: CGPoint(x: left + span * 0.36, y: midY - h * 0.13))
                    path.addLine(to: CGPoint(x: left + span * 0.48, y: midY + h * 0.17))
                    path.addLine(to: CGPoint(x: left + span * 0.62, y: midY - h * 0.21))
                    path.addLine(to: CGPoint(x: left + span * 0.74, y: midY))
                    path.addLine(to: CGPoint(x: left + span, y: midY))

                    context.stroke(
                        path,
                        with: .color(Color(red: 0.04, green: 0.58, blue: 0.45)),
                        style: StrokeStyle(lineWidth: max(1.4, size * 0.048), lineCap: .round, lineJoin: .round)
                    )
                }
                .frame(width: chipSize, height: chipSize)
                .offset(y: -stepY)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8)
        )
        .frame(width: size, height: size)
        .shadow(color: Color(red: 0.04, green: 0.56, blue: 0.44).opacity(0.28), radius: size * 0.12, y: size * 0.05)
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
                    Color(red: 0.12, green: 0.78, blue: 0.56).opacity(isDark ? 0.11 : 0.09),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 520
            )

            RadialGradient(
                colors: [
                    Color(red: 0.16, green: 0.58, blue: 0.96).opacity(isDark ? 0.09 : 0.07),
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

// MARK: - Blackmagic-Style Dual Sweeping Disk Speedometer Gauge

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
            Text(title)
                .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                .tracking(1.1)
                .foregroundColor(accent)

            ZStack {
                Canvas { context, size in
                    let cx = size.width * 0.5
                    let cy = size.height * 0.56
                    let radius = min(size.width, size.height) * 0.43
                    let startDeg: Double = 145
                    let sweepDeg: Double = 250
                    let endDeg = startDeg + sweepDeg

                    // Background arc track
                    var track = Path()
                    track.addArc(
                        center: CGPoint(x: cx, y: cy),
                        radius: radius,
                        startAngle: .degrees(startDeg),
                        endAngle: .degrees(endDeg),
                        clockwise: false
                    )
                    context.stroke(
                        track,
                        with: .color(theme.isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.09)),
                        style: StrokeStyle(lineWidth: 11, lineCap: .round)
                    )

                    // Precision radial tick marks (major & minor)
                    let tickCount = 24
                    for i in 0...tickCount {
                        let frac = Double(i) / Double(tickCount)
                        let deg = startDeg + sweepDeg * frac
                        let rad = deg * .pi / 180.0
                        let isMajor = (i % 4 == 0)
                        let rOuter = radius - 11
                        let rInner = rOuter - (isMajor ? 8.5 : 4.5)
                        var tick = Path()
                        tick.move(to: CGPoint(x: cx + cos(rad) * rInner, y: cy + sin(rad) * rInner))
                        tick.addLine(to: CGPoint(x: cx + cos(rad) * rOuter, y: cy + sin(rad) * rOuter))
                        let lit = frac <= clamped && valueMBps > 0
                        context.stroke(
                            tick,
                            with: .color(lit ? accent.opacity(0.95) : (theme.isDark ? Color.white.opacity(isMajor ? 0.28 : 0.14) : Color.black.opacity(isMajor ? 0.26 : 0.12))),
                            lineWidth: isMajor ? 1.8 : 1.0
                        )
                    }

                    // Active glowing sweep arc
                    if clamped > 0.005 {
                        let activeEnd = startDeg + sweepDeg * clamped
                        var activeArc = Path()
                        activeArc.addArc(
                            center: CGPoint(x: cx, y: cy),
                            radius: radius,
                            startAngle: .degrees(startDeg),
                            endAngle: .degrees(activeEnd),
                            clockwise: false
                        )
                        context.stroke(
                            activeArc,
                            with: .color(accent),
                            style: StrokeStyle(lineWidth: 11, lineCap: .round)
                        )
                    }

                    // Precision speedometer needle
                    let needleDeg = startDeg + sweepDeg * clamped
                    let needleRad = needleDeg * .pi / 180.0
                    let tipR = radius - 14
                    let tailR: CGFloat = 12
                    var needle = Path()
                    needle.move(to: CGPoint(x: cx - cos(needleRad) * tailR, y: cy - sin(needleRad) * tailR))
                    needle.addLine(to: CGPoint(x: cx + cos(needleRad) * tipR, y: cy + sin(needleRad) * tipR))
                    context.stroke(
                        needle,
                        with: .color(theme.isDark ? Color.white.opacity(0.92) : Color(red: 0.12, green: 0.14, blue: 0.18)),
                        style: StrokeStyle(lineWidth: 2.6, lineCap: .round)
                    )

                    // Center hub cap
                    let hubRect = CGRect(x: cx - 6, y: cy - 6, width: 12, height: 12)
                    context.fill(Path(ellipseIn: hubRect), with: .color(accent))
                    let innerHub = CGRect(x: cx - 2.5, y: cy - 2.5, width: 5, height: 5)
                    context.fill(Path(ellipseIn: innerHub), with: .color(.white))
                }
                .frame(height: 158)
                .shadow(color: isActive ? accent.opacity(0.28) : .clear, radius: 10)

                // Digital MB/s Readout tucked cleanly below the hub
                VStack(spacing: 1) {
                    Text(valueMBps > 0 ? String(format: "%.0f", valueMBps) : "—")
                        .font(.system(size: 26, weight: .heavy, design: .monospaced))
                        .foregroundColor(valueMBps > 0 ? theme.primaryText : theme.secondaryText)
                        .monospacedDigit()
                    Text("MB/s")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }
                .offset(y: 44)
            }

            // Scale endpoints + 4K Random sub-readout
            HStack {
                Text("0")
                Spacer()
                Text(random4KMBps > 0 ? String(format: "4K: %.1f MB/s", random4KMBps) : "4K: — MB/s")
                    .foregroundColor(theme.primaryText.opacity(0.78))
                Spacer()
                Text(String(format: "%.0f", maxScaleMBps))
            }
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            .foregroundColor(theme.secondaryText)
            .padding(.horizontal, 12)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.subtleTrackFill))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isActive ? accent.opacity(0.45) : theme.flatCardBorder, lineWidth: 1)
        )
    }
}
