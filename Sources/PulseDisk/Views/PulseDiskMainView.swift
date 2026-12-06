import AppKit
import PulseDiskCore
import SwiftUI

private final class MainViewUIStateBox: ObservableObject {
    @Published var isCalibrationExpanded: Bool = false
    @Published var expandedSmartAttributeID: String? = nil
}

struct PulseDiskMainView: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    @StateObject private var uiState = MainViewUIStateBox()

    var body: some View {
        let theme = StudioTheme(isDark: viewModel.effectiveIsDark)

        ZStack {
            // Global behind-window Liquid Glass vibrancy backdrop
            LiquidGlassBackdrop(isDark: theme.isDark)

            // Concept 1: Apple Music Floating Left Split + Floating Liquid Glass Canvas
            HStack(spacing: 12) {
                PulseDiskLeftRail(viewModel: viewModel, theme: theme)
                    .padding(.vertical, 12)
                    .padding(.leading, 12)

                VStack(spacing: 10) {
                    floatingGlassTopHeader(theme: theme)
                        .padding(.top, 12)
                        .padding(.trailing, 12)

                    if let advisory = viewModel.runtime?.installationAdvisories.first(where: { $0.isWarning }) {
                        advisoryBanner(title: advisory.title, theme: theme)
                            .padding(.trailing, 12)
                    }

                    ZStack(alignment: .bottom) {
                        ScrollView(.vertical, showsIndicators: true) {
                            VStack(alignment: .leading, spacing: 14) {
                                switch viewModel.activeSection {
                                case .health:
                                    summaryHealthSection(theme: theme)
                                case .speedTest:
                                    speedTestToolsSection(theme: theme)
                                case .details:
                                    smartDetailsSection(theme: theme)
                                case .activity:
                                    activitySystemSection(theme: theme)
                                }
                            }
                            .padding(.top, 2)
                            .padding(.trailing, 12)
                            .padding(.bottom, 74) // Clearance for floating bottom glass dock
                        }

                        // Apple Music–style Floating Liquid Glass Bottom Status Bar
                        if let drive = viewModel.selectedDrive {
                            floatingBottomGlassBar(drive: drive, theme: theme)
                                .padding(.trailing, 12)
                                .padding(.bottom, 12)
                        }
                    }
                }
            }

            // Floating Toast Pill
            if let toast = viewModel.statusToast {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(theme.signalMint)
                        Text(toast)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(theme.primaryText)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .liquidGlass(isDark: theme.isDark, cornerRadius: 999)
                    .padding(.bottom, 68)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .preferredColorScheme(viewModel.effectiveColorScheme)
        .sheet(isPresented: $viewModel.isShowingSmartctlSheet) {
            smartctlDecoderSheet(theme: theme)
        }
        .sheet(isPresented: $viewModel.isShowingSettingsSheet) {
            PulseDiskSettingsAndAboutSheet(viewModel: viewModel, theme: theme)
        }
    }

    // MARK: - Floating Liquid Glass Top Header Bar

    private func floatingGlassTopHeader(theme: StudioTheme) -> some View {
        let drive = viewModel.selectedDrive
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(viewModel.activeSection.rawValue)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    if let drive {
                        Text("\(drive.volumeName) · \(drive.model)")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(theme.secondaryText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(theme.subtleTrackFill))
                            .lineLimit(1)
                    }
                }
                Text(viewModel.activeSection.headerPrompt)
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(theme.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            // Refresh Glass Pill
            Button {
                viewModel.refreshTelemetry(recordToHistory: false, showToast: true)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("Refresh")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundColor(theme.primaryText.opacity(0.90))
                .padding(.horizontal, 11)
                .padding(.vertical, 6.5)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(theme.subtleTrackFill))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help("Refresh Read-Only Telemetry (⌘R)")

            // 3-Icon Theme Switcher Pill
            HStack(spacing: 2) {
                ForEach(AppThemeMode.allCases) { mode in
                    let active = viewModel.preferences.themeMode == mode
                    Button {
                        viewModel.preferences.themeMode = mode
                    } label: {
                        Image(systemName: mode.icon)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(active ? theme.primaryText : theme.secondaryText)
                            .frame(width: 26, height: 24)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(active ? theme.activeSegmentFill : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help(mode.menuTitle)
                }
            }
            .padding(2.5)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(theme.subtleTrackFill))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // Export Dropdown Menu
            Menu {
                Button {
                    viewModel.logManualSnapshot()
                } label: {
                    Label("Log Wear Snapshot (⌘S)", systemImage: "camera.aperture")
                }
                Divider()
                Button {
                    viewModel.copyHealthCardPNGToClipboard()
                } label: {
                    Label("Copy 2x Health Card PNG (⌘C)", systemImage: "doc.on.clipboard")
                }
                Button {
                    viewModel.saveHealthCardPNGToDisk()
                } label: {
                    Label("Save 2x Health Card PNG… (⇧⌘S)", systemImage: "photo")
                }
                Divider()
                Button {
                    viewModel.copyMarkdownReportToClipboard()
                } label: {
                    Label("Copy Markdown Report (⇧⌘C)", systemImage: "doc.plaintext")
                }
                Button {
                    viewModel.exportDiagnosticReportToDisk()
                } label: {
                    Label("Export Diagnostic Report (.md)… (⌘E)", systemImage: "square.and.arrow.up")
                }
                Divider()
                Button {
                    viewModel.isShowingSmartctlSheet = true
                } label: {
                    Label("Decode smartctl Output… (⌘I)", systemImage: "doc.text.magnifyingglass")
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Export")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundColor(theme.primaryText)
                .padding(.horizontal, 11)
                .padding(.vertical, 6.5)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(theme.subtleTrackFill))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .pointingHandCursor()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)
    }

    // MARK: - Apple Music–Style Floating Bottom Liquid Glass Status Bar

    private func floatingBottomGlassBar(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let proj = viewModel.currentProjection
        let paceText = StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay)
        let tempText = drive.temperatureCelsius.map { "\($0) °C" } ?? "N/A"
        let accent = theme.tierColor(drive.overallHealthTier)

        return HStack(spacing: 12) {
            HStack(spacing: 8) {
                PulseDiskLogoMark(size: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text(drive.volumeName)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Text("\(drive.overallHealthRating)/100 · \(tempText) · \(paceText)")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }
            }

            HealthStatusPill(tier: drive.overallHealthTier, theme: theme)

            Spacer(minLength: 8)

            if viewModel.activeSection != .speedTest {
                Button {
                    viewModel.activeSection = .speedTest
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "gauge.with.needle.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("Open Speed Test")
                            .font(.system(size: 11.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 6.5)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: [Color(red: 0.04, green: 0.62, blue: 0.46), Color(red: 0.08, green: 0.78, blue: 0.56)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    )
                    .shadow(color: accent.opacity(0.32), radius: 8, y: 2)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            } else {
                Text(viewModel.isBenchmarkRunning ? viewModel.benchmarkPhase.rawValue : "Ready for uncached benchmark")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(theme.secondaryText)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .liquidGlass(isDark: theme.isDark, cornerRadius: 999)
    }

    private func advisoryBanner(title: String, theme: StudioTheme) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(theme.amberWarn)
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(theme.primaryText)
            Spacer()
            Button("Safety Guide") {
                viewModel.openSettings(tab: .forceInstallGuide)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
    }

    // MARK: - 1. SUMMARY PAGE (Hero Card + 4-Tile Strip + Lifespan Trajectory + Easy-to-Use Checks List)

    @ViewBuilder
    private func summaryHealthSection(theme: StudioTheme) -> some View {
        if let drive = viewModel.selectedDrive {
            let proj = viewModel.currentProjection
            let scoreColor = theme.tierColor(drive.overallHealthTier)

            // Hero Summary Liquid Glass Card
            HStack(alignment: .center, spacing: 24) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(drive.overallHealthRating)")
                        .font(.system(size: 62, weight: .bold, design: .rounded))
                        .foregroundColor(scoreColor)
                        .monospacedDigit()
                        .lineLimit(1)
                    Text("Health score / 100")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(theme.secondaryText)
                }
                .frame(minWidth: 118, alignment: .leading)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(summaryHeadline(for: drive))
                            .font(.system(size: 19, weight: .bold))
                            .foregroundColor(theme.primaryText)
                        Spacer(minLength: 4)
                        Text(drive.source.badgeTitle)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(theme.secondaryText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(theme.subtleTrackFill))
                    }

                    Text(summarySubtitle(drive: drive, proj: proj))
                        .font(.system(size: 12.5))
                        .foregroundColor(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    HeartbeatPulseWaveform(accent: scoreColor)
                        .padding(.top, 2)
                }
            }
            .padding(20)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 18)

            // 4-Column Liquid Glass Metric Strip
            let wearUsed = drive.percentageUsed ?? max(0, 100 - drive.overallHealthRating)
            let tbwStr = drive.totalBytesWritten.map { StorageFormatter.bytes($0, decimals: 1) }
                ?? StorageFormatter.bytes(drive.bootBytesWritten, decimals: 1)
            let tempStr = drive.temperatureCelsius.map { "\($0) °C" } ?? "N/A"
            let freePctInt = Int(drive.freeSpacePercent.rounded())

            HStack(spacing: 12) {
                glassSummaryTile(
                    label: "Wear used",
                    value: "\(wearUsed)%",
                    sub: drive.ssdLifetimeLeftPercent.map { "\($0)% rated endurance left" } ?? "of rated endurance",
                    accent: scoreColor,
                    theme: theme
                )
                glassSummaryTile(
                    label: "Data written",
                    value: tbwStr,
                    sub: drive.totalBytesWritten != nil ? "Lifetime TBW" : "Since last boot",
                    accent: theme.systemBlueAccent,
                    theme: theme
                )
                glassSummaryTile(
                    label: "NAND temp",
                    value: tempStr,
                    sub: "Safe below \(viewModel.preferences.tempWarningCelsius) °C",
                    accent: (drive.temperatureCelsius ?? 0) >= viewModel.preferences.tempWarningCelsius ? theme.amberWarn : theme.signalMint,
                    theme: theme
                )
                glassSummaryTile(
                    label: "Free space",
                    value: "\(freePctInt)%",
                    sub: "\(StorageFormatter.bytes(drive.availableCapacityBytes, decimals: 1)) / \(StorageFormatter.bytes(drive.totalCapacityBytes, decimals: 0))",
                    accent: drive.freeSpacePercent < viewModel.preferences.freeSpaceWarningPercent ? theme.amberWarn : theme.signalMint,
                    theme: theme
                )
            }

            // Bottom Split: Lifespan Trajectory + Easy-to-Use Checks List
            HStack(alignment: .top, spacing: 14) {
                lifespanTrajectoryCard(drive: drive, proj: proj, theme: theme)
                    .frame(maxWidth: .infinity)
                checksListCard(drive: drive, theme: theme)
                    .frame(maxWidth: .infinity)
            }
        } else {
            emptyDriveCard(theme: theme)
        }
    }

    private func summaryHeadline(for drive: DriveSnapshot) -> String {
        switch drive.overallHealthTier {
        case .ok: return "Your SSD is in excellent shape."
        case .warning: return "SSD is healthy, with minor items to watch."
        case .preFail: return "Elevated SSD wear or errors detected."
        case .failed: return "Critical SSD health alert — back up now."
        case .unknown: return "Drive detected with partial S.M.A.R.T. access."
        }
    }

    private func summarySubtitle(drive: DriveSnapshot, proj: LifespanProjection) -> String {
        let pace = StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay)
        let yrs = proj.ratedRemainingYears ?? proj.industryRemainingYears
        if yrs >= 20 {
            return "No hardware faults found. At your usual \(pace), rated endurance will outlast this Mac by decades."
        }
        return "At your current \(pace), projected remaining rated lifespan is approximately \(StorageFormatter.years(yrs))."
    }

    private func glassSummaryTile(label: String, value: String, sub: String, accent: Color, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle().fill(accent).frame(width: 6, height: 6)
                Text(label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(theme.secondaryText)
            }
            Text(value)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundColor(theme.primaryText)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub)
                .font(.system(size: 10.5))
                .foregroundColor(theme.secondaryText)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)
    }

    private func lifespanTrajectoryCard(drive: DriveSnapshot, proj: LifespanProjection, theme: StudioTheme) -> some View {
        let primaryYears = proj.ratedRemainingYears ?? proj.industryRemainingYears
        let cappedFrac = min(1.0, max(0.06, primaryYears / 20.0))
        let wearOutLabel = primaryYears >= 50 ? "50+ yrs ›" : StorageFormatter.years(primaryYears)

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("How long it will last")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Text("At \(StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay)) (\(StorageFormatter.bytes(proj.annualProjectedWriteBytes))/yr)")
                        .font(.system(size: 11))
                        .foregroundColor(theme.secondaryText)
                }
                Spacer()
                Text("wear-out: \(wearOutLabel)")
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.signalMint)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(theme.signalMint.opacity(theme.isDark ? 0.16 : 0.12)))
            }

            // 0–20 Year Horizon Timeline with Typical Mac Replacement Zone
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Spacer().frame(width: 44)
                    Text("Typical Mac replacement (5–8 yrs)")
                        .font(.system(size: 10, weight: .medium))
                        .italic()
                        .foregroundColor(theme.secondaryText)
                    Spacer()
                }

                GeometryReader { geo in
                    let w = geo.size.width
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(theme.subtleTrackFill)
                            .frame(height: 11)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [theme.signalMint, theme.signalMint.opacity(0.65)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(12, w * CGFloat(cappedFrac)), height: 11)

                        // Hatched 5–8 yr replacement zone
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(theme.primaryText.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            .background(RoundedRectangle(cornerRadius: 4).fill(theme.primaryText.opacity(0.08)))
                            .frame(width: max(36, w * 0.16), height: 22)
                            .offset(x: w * 0.25)

                        // Today marker
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(theme.primaryText)
                            .frame(width: 2.5, height: 20)
                    }
                }
                .frame(height: 24)

                HStack {
                    Text("Today")
                    Spacer()
                    Text("5 yrs")
                    Spacer()
                    Text("10 yrs")
                    Spacer()
                    Text("15 yrs")
                    Spacer()
                    Text("20 yrs")
                }
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(theme.secondaryText)
            }

            // 3-Model Compact Summary Strip
            HStack(spacing: 8) {
                horizonMiniPill(title: "Rated Wear", value: proj.ratedRemainingYears.map { StorageFormatter.years($0) } ?? "N/A", theme: theme)
                horizonMiniPill(title: "Industry TBW", value: StorageFormatter.years(proj.industryRemainingYears), theme: theme)
                horizonMiniPill(title: "Extended Ceiling", value: StorageFormatter.years(proj.enduranceCeilingRemainingYears), theme: theme)
            }

            Text(proj.plainExplanation)
                .font(.system(size: 11.5))
                .foregroundColor(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            // Expandable Calibration Controls
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    uiState.isCalibrationExpanded.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: uiState.isCalibrationExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9.5, weight: .bold))
                    Text("Calibrate Mac age & daily write pace")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundColor(theme.signalMint)
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            if uiState.isCalibrationExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    Divider().overlay(theme.hairline)

                    Toggle("Custom Mac / SSD Ownership Days (\(Int(viewModel.preferences.customOwnedDays))d)", isOn: $viewModel.preferences.useCustomOwnedDays)
                        .font(.system(size: 11, weight: .medium))

                    if viewModel.preferences.useCustomOwnedDays {
                        Slider(value: $viewModel.preferences.customOwnedDays, in: 30...3650, step: 30)
                            .tint(theme.signalMint)
                    }

                    Toggle("Simulate Daily Writes (\(Int(viewModel.preferences.scenarioWriteGBPerDay)) GB/day)", isOn: $viewModel.preferences.useScenarioWriteOverride)
                        .font(.system(size: 11, weight: .medium))

                    if viewModel.preferences.useScenarioWriteOverride {
                        Slider(value: $viewModel.preferences.scenarioWriteGBPerDay, in: 10...500, step: 10)
                            .tint(theme.systemBlueAccent)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(18)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 18)
    }

    private func horizonMiniPill(title: String, value: String, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(theme.secondaryText)
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(theme.primaryText)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
    }

    private func checksListCard(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let checks = buildHealthChecks(drive: drive)
        let passedCount = checks.filter(\.passed).count

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Health Checks")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text("\(passedCount) of \(checks.count) passed")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(passedCount == checks.count ? theme.signalMint : theme.amberWarn)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill((passedCount == checks.count ? theme.signalMint : theme.amberWarn).opacity(theme.isDark ? 0.16 : 0.12)))
            }

            VStack(spacing: 0) {
                ForEach(Array(checks.enumerated()), id: \.offset) { idx, item in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: item.passed ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(item.passed ? theme.signalMint : theme.amberWarn)
                            .padding(.top, 1)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(theme.primaryText)
                            Text(item.detail)
                                .font(.system(size: 11))
                                .foregroundColor(theme.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 9)

                    if idx < checks.count - 1 {
                        Rectangle().fill(theme.hairline).frame(height: 1)
                    }
                }
            }
        }
        .padding(18)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 18)
    }

    private struct HealthCheckItem {
        let title: String
        let detail: String
        let passed: Bool
    }

    private func buildHealthChecks(drive: DriveSnapshot) -> [HealthCheckItem] {
        let critOK = (drive.criticalWarningBits ?? 0) == 0
        let sparePct = drive.availableSparePercent ?? 100
        let spareOK = sparePct >= (drive.availableSpareThresholdPercent ?? 10)
        let mediaErrs = drive.mediaAndIntegrityErrors ?? 0
        let mediaOK = mediaErrs == 0
        let temp = drive.temperatureCelsius
        let tempLimit = viewModel.preferences.tempWarningCelsius
        let tempOK = (temp ?? 35) < tempLimit
        let freePct = Int(drive.freeSpacePercent.rounded())
        let freeLimit = Int(viewModel.preferences.freeSpaceWarningPercent)
        let freeOK = freePct >= freeLimit

        return [
            HealthCheckItem(
                title: critOK ? "No critical warnings" : "Critical warning flag set",
                detail: critOK ? "The NVMe controller reports zero hardware alarms." : "Controller reported warning bitmask \(drive.criticalWarningBits ?? 0).",
                passed: critOK
            ),
            HealthCheckItem(
                title: "Spare blocks at \(sparePct)%",
                detail: spareOK ? "Reserve flash for replacing worn NAND cells is healthy." : "Spare NAND blocks are approaching controller threshold.",
                passed: spareOK
            ),
            HealthCheckItem(
                title: "\(mediaErrs) media integrity errors",
                detail: mediaOK ? "No data blocks have failed an integrity check." : "Unrecovered media errors detected — back up important data.",
                passed: mediaOK
            ),
            HealthCheckItem(
                title: temp.map { "\($0) °C drive temperature" } ?? "Temperature normal",
                detail: tempOK ? "Comfortably below your \(tempLimit) °C warning level." : "Above your \(tempLimit) °C thermal threshold.",
                passed: tempOK
            ),
            HealthCheckItem(
                title: "\(freePct)% free APFS headroom",
                detail: freeOK ? "Above the \(freeLimit)% recommended for smooth wear-levelling." : "Below \(freeLimit)% — freeing space reduces write amplification.",
                passed: freeOK
            )
        ]
    }

    // MARK: - 2. SPEED TEST PAGE (Stand-Out Test Button + Visible Tools & Config + Bars + Workload Grid + Test Results Table)

    private func speedTestToolsSection(theme: StudioTheme) -> some View {
        let res = viewModel.lastBenchmarkResult
        let writeMBs = viewModel.isBenchmarkRunning ? viewModel.liveWriteMBps : (res?.sequentialWriteMBps ?? 0)
        let readMBs = viewModel.isBenchmarkRunning ? viewModel.liveReadMBps : (res?.sequentialReadMBps ?? 0)
        let r4kWrite = viewModel.isBenchmarkRunning ? viewModel.liveRandom4KWriteMBps : (res?.random4KWriteMBps ?? 0)
        let r4kRead = viewModel.isBenchmarkRunning ? viewModel.liveRandom4KReadMBps : (res?.random4KReadMBps ?? 0)
        let maxScale = max(4000.0, max(writeMBs, readMBs) * 1.15)
        let ratedTBW = UInt64(max(150_000_000_000_000, (viewModel.selectedDrive?.totalCapacityBytes ?? 512_000_000_000) * 600))
        let wearText = viewModel.benchmarkStressSize.wearImpactPercentText(ratedTBWBytes: ratedTBW)

        return VStack(alignment: .leading, spacing: 14) {
            // HERO BENCHMARK BAR + STAND-OUT TEST BUTTON + ALL VISIBLE TOOLS & CONFIG
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text("Uncached Disk Speed Benchmark")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(theme.primaryText)
                            Text("F_NOCACHE")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(theme.signalMint)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(theme.signalMint.opacity(theme.isDark ? 0.18 : 0.13)))
                        }
                        Text(viewModel.isBenchmarkRunning ? "Running: \(viewModel.benchmarkPhase.rawValue)…" : "Measures real NAND throughput bypassing macOS RAM cache. Temporary test file is automatically deleted.")
                            .font(.system(size: 11.5))
                            .foregroundColor(theme.secondaryText)
                            .lineLimit(2)
                    }

                    Spacer(minLength: 10)

                    // STAND-OUT PRIMARY TEST BUTTON!
                    Button {
                        if viewModel.isBenchmarkRunning {
                            viewModel.stopSpeedBenchmark()
                        } else {
                            viewModel.startSpeedBenchmark()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if viewModel.isBenchmarkRunning {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(.white)
                            } else {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 13, weight: .bold))
                            }
                            VStack(alignment: .leading, spacing: 0) {
                                Text(viewModel.isBenchmarkRunning ? "STOP TEST" : "START SPEED TEST")
                                    .font(.system(size: 13, weight: .heavy))
                                    .tracking(0.4)
                                Text(viewModel.isBenchmarkRunning ? "\(Int(viewModel.benchmarkProgress * 100))% complete" : "\(viewModel.benchmarkStressSize.displayTitle)")
                                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                    .opacity(0.90)
                            }
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: viewModel.isBenchmarkRunning
                                            ? [Color(red: 0.92, green: 0.24, blue: 0.30), Color(red: 0.78, green: 0.16, blue: 0.24)]
                                            : [Color(red: 0.04, green: 0.60, blue: 0.45), Color(red: 0.10, green: 0.80, blue: 0.56)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.38), lineWidth: 1)
                        )
                        .shadow(
                            color: (viewModel.isBenchmarkRunning ? theme.brandAccent : theme.signalMint).opacity(0.45),
                            radius: 14,
                            y: 4
                        )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                if viewModel.isBenchmarkRunning {
                    ProgressView(value: viewModel.benchmarkProgress)
                        .tint(theme.signalMint)
                }

                Divider().overlay(theme.hairline)

                // VISIBLE BENCHMARK CONFIGURATION & TOOLS ROW
                HStack(alignment: .top, spacing: 14) {
                    // Tool 1: Stress File Size Picker
                    VStack(alignment: .leading, spacing: 6) {
                        Text("TEST FILE SIZE")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.5)
                            .foregroundColor(theme.sectionHeaderText)

                        HStack(spacing: 4) {
                            ForEach(BenchmarkStressSize.allCases) { sz in
                                let active = viewModel.benchmarkStressSize == sz
                                let shortLabel = sz == .quick256MB ? "256 MB" : (sz == .standard1GB ? "1 GB" : "4 GB")
                                Button {
                                    viewModel.benchmarkStressSize = sz
                                } label: {
                                    Text(shortLabel)
                                        .font(.system(size: 11.5, weight: active ? .bold : .medium, design: .monospaced))
                                        .foregroundColor(active ? theme.primaryText : theme.secondaryText)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .fill(active ? theme.activeSegmentFill : Color.clear)
                                        )
                                }
                                .buttonStyle(.plain)
                                .disabled(viewModel.isBenchmarkRunning)
                                .pointingHandCursor()
                            }
                        }
                        .padding(3)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
                    }

                    // Tool 2: Target Volume / Folder Selector
                    VStack(alignment: .leading, spacing: 6) {
                        Text("TARGET VOLUME / FOLDER")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.5)
                            .foregroundColor(theme.sectionHeaderText)

                        HStack(spacing: 6) {
                            Image(systemName: "folder.fill")
                                .font(.system(size: 11))
                                .foregroundColor(theme.systemBlueAccent)
                            Text(viewModel.benchmarkTargetURL?.path ?? viewModel.benchmarkTargetDisplayName)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundColor(theme.primaryText)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .frame(maxWidth: 230, alignment: .leading)

                            Button("Choose…") {
                                viewModel.chooseBenchmarkFolder()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(viewModel.isBenchmarkRunning)

                            if viewModel.benchmarkTargetURL != nil {
                                Button("Reset") {
                                    viewModel.benchmarkTargetURL = nil
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isBenchmarkRunning)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
                    }

                    Spacer(minLength: 4)

                    // Tool 3: Wear Impact & Cleanup Guarantee
                    VStack(alignment: .leading, spacing: 5) {
                        Text("WEAR & SAFETY")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.5)
                            .foregroundColor(theme.sectionHeaderText)
                        Text("\(wearText) · Temp file auto-deleted on Stop or Quit.")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: 230, alignment: .leading)
                }

                if let err = viewModel.benchmarkErrorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(theme.brandAccent)
                        Text(err)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(theme.brandAccent)
                    }
                }
            }
            .padding(18)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 18)

            // LIVE THROUGHPUT BARS + 2×2 WORKLOAD READINESS GRID
            HStack(alignment: .top, spacing: 14) {
                // Horizontal Speed Bars Card
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Measured Throughput")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(theme.primaryText)
                        Spacer()
                        if let res, let t0 = res.startTempCelsius, let t1 = res.endTempCelsius {
                            Text("NAND \(t0)°C → \(t1)°C")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(theme.secondaryText)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(theme.subtleTrackFill))
                        }
                    }

                    speedBarRow(label: "Seq Write", valueMBs: writeMBs, maxMBs: maxScale, color: theme.signalMint, theme: theme)
                    speedBarRow(label: "Seq Read", valueMBs: readMBs, maxMBs: maxScale, color: theme.systemBlueAccent, theme: theme)
                    speedBarRow(label: "4K Write", valueMBs: r4kWrite, maxMBs: max(400, r4kWrite * 1.25), color: theme.signalMint.opacity(0.82), theme: theme)
                    speedBarRow(label: "4K Read", valueMBs: r4kRead, maxMBs: max(250, r4kRead * 1.25), color: theme.systemBlueAccent.opacity(0.82), theme: theme)
                }
                .padding(18)
                .frame(maxWidth: .infinity)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 18)

                // 2×2 Pro Workload Readiness Card
                VStack(alignment: .leading, spacing: 12) {
                    Text("Workload Readiness")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(theme.primaryText)

                    let previewResult = res ?? DiskSpeedBenchmarkResult(
                        targetVolumeName: viewModel.benchmarkTargetDisplayName,
                        stressSizeMB: viewModel.benchmarkStressSize.rawValue,
                        sequentialWriteMBps: 0,
                        sequentialReadMBps: 0,
                        random4KWriteMBps: 0,
                        random4KReadMBps: 0
                    )
                    let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
                    LazyVGrid(columns: cols, spacing: 10) {
                        ForEach(previewResult.workloadReadiness) { item in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: res == nil ? "circle.dashed" : (item.passed ? "checkmark.circle.fill" : "xmark.circle.fill"))
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(res == nil ? theme.secondaryText : (item.passed ? theme.signalMint : theme.amberWarn))
                                    .padding(.top, 1)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(theme.primaryText)
                                        .lineLimit(1)
                                    Text(item.requirement)
                                        .font(.system(size: 10))
                                        .foregroundColor(theme.secondaryText)
                                        .lineLimit(2)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(theme.subtleTrackFill))
                        }
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 18)
            }

            // TEST RESULTS TABLE (Multi-Run Benchmark Log)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Test Results Table")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(theme.primaryText)
                        Text("Recorded speed test runs with throughput and NAND temperature delta.")
                            .font(.system(size: 11))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                    if !viewModel.benchmarkHistory.isEmpty {
                        Button("Clear Table") {
                            viewModel.clearBenchmarkHistory()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                // Table Column Header
                HStack(spacing: 8) {
                    Text("TIME").frame(width: 72, alignment: .leading)
                    Text("DRIVE").frame(maxWidth: .infinity, alignment: .leading)
                    Text("SIZE").frame(width: 58, alignment: .trailing)
                    Text("SEQ WRITE").frame(width: 92, alignment: .trailing)
                    Text("SEQ READ").frame(width: 92, alignment: .trailing)
                    Text("4K WRITE").frame(width: 82, alignment: .trailing)
                    Text("4K READ").frame(width: 82, alignment: .trailing)
                    Text("TEMP Δ").frame(width: 72, alignment: .trailing)
                }
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(theme.sectionHeaderText)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.subtleTrackFill))

                if viewModel.benchmarkHistory.isEmpty {
                    Text("No test results yet — click START SPEED TEST above to record your first uncached benchmark run.")
                        .font(.system(size: 12))
                        .foregroundColor(theme.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 20)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(viewModel.benchmarkHistory.enumerated()), id: \.element.id) { idx, run in
                            let sizeLabel = run.stressSizeMB >= 1024 ? "\(run.stressSizeMB / 1024) GB" : "\(run.stressSizeMB) MB"
                            HStack(spacing: 8) {
                                Text(Self.timeFormatter.string(from: run.timestamp))
                                    .frame(width: 72, alignment: .leading)
                                    .foregroundColor(theme.secondaryText)
                                Text(run.targetVolumeName)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .foregroundColor(theme.primaryText)
                                    .lineLimit(1)
                                Text(sizeLabel)
                                    .frame(width: 58, alignment: .trailing)
                                    .foregroundColor(theme.secondaryText)
                                Text(String(format: "%.0f MB/s", run.sequentialWriteMBps))
                                    .frame(width: 92, alignment: .trailing)
                                    .foregroundColor(theme.signalMint)
                                    .fontWeight(.bold)
                                Text(String(format: "%.0f MB/s", run.sequentialReadMBps))
                                    .frame(width: 92, alignment: .trailing)
                                    .foregroundColor(theme.systemBlueAccent)
                                    .fontWeight(.bold)
                                Text(String(format: "%.1f MB/s", run.random4KWriteMBps))
                                    .frame(width: 82, alignment: .trailing)
                                    .foregroundColor(theme.primaryText)
                                Text(String(format: "%.1f MB/s", run.random4KReadMBps))
                                    .frame(width: 82, alignment: .trailing)
                                    .foregroundColor(theme.primaryText)
                                Text(tempDeltaText(run))
                                    .frame(width: 72, alignment: .trailing)
                                    .foregroundColor(theme.secondaryText)
                            }
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)

                            if idx < viewModel.benchmarkHistory.count - 1 {
                                Rectangle().fill(theme.hairline).frame(height: 1)
                            }
                        }
                    }
                }
            }
            .padding(18)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 18)
        }
    }

    private func speedBarRow(label: String, valueMBs: Double, maxMBs: Double, color: Color, theme: StudioTheme) -> some View {
        let frac = maxMBs > 0 ? min(1.0, max(0.0, valueMBs / maxMBs)) : 0
        let valText = valueMBs > 0
            ? (valueMBs >= 100 ? String(format: "%.0f MB/s", valueMBs) : String(format: "%.1f MB/s", valueMBs))
            : "— MB/s"

        return HStack(spacing: 12) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(theme.primaryText)
                .frame(width: 68, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.subtleTrackFill)
                    if frac > 0 {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [color.opacity(0.85), color],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(8, geo.size.width * CGFloat(frac)))
                    }
                }
            }
            .frame(height: 9)

            Text(valText)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(valueMBs > 0 ? theme.primaryText : theme.secondaryText)
                .frame(width: 86, alignment: .trailing)
        }
        .frame(height: 20)
    }

    private func tempDeltaText(_ run: DiskSpeedBenchmarkResult) -> String {
        guard let t0 = run.startTempCelsius, let t1 = run.endTempCelsius else { return "—" }
        let d = t1 - t0
        return d >= 0 ? "+\(d) °C" : "\(d) °C"
    }

    // MARK: - 3. S.M.A.R.T. & SNAPSHOTS PAGE (Easy-to-Scan Register List + Snapshots + Report Tools)

    @ViewBuilder
    private func smartDetailsSection(theme: StudioTheme) -> some View {
        if let drive = viewModel.selectedDrive {
            // Quick Action Bar
            HStack(spacing: 10) {
                Button {
                    viewModel.logManualSnapshot()
                } label: {
                    Label("Log Wear Snapshot", systemImage: "camera.aperture")
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.signalMint)

                Button {
                    viewModel.isShowingSmartctlSheet = true
                } label: {
                    Label("Decode smartctl…", systemImage: "doc.text.magnifyingglass")
                }
                .buttonStyle(.bordered)

                Button {
                    viewModel.copyHealthCardPNGToClipboard()
                } label: {
                    Label("Copy 2x Health Card", systemImage: "photo")
                }
                .buttonStyle(.bordered)

                Button {
                    viewModel.exportDiagnosticReportToDisk()
                } label: {
                    Label("Export .md Report", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)

                Spacer()
            }
            .padding(14)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)

            // Full S.M.A.R.T. Register List
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("S.M.A.R.T. Attributes List")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(theme.primaryText)
                        Text("Click any attribute row to expand its plain-English hardware explanation.")
                            .font(.system(size: 11))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                    Text("\(drive.indicators.count) attributes · \(drive.redactedSerial(hideSerial: viewModel.preferences.hideSerialNumbers))")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }

                VStack(spacing: 0) {
                    ForEach(Array(drive.indicators.enumerated()), id: \.element.id) { idx, attr in
                        let expanded = uiState.expandedSmartAttributeID == attr.id
                        VStack(alignment: .leading, spacing: 6) {
                            Button {
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    uiState.expandedSmartAttributeID = expanded ? nil : attr.id
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundColor(theme.secondaryText)
                                        .frame(width: 12)

                                    Text(attr.name)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundColor(theme.primaryText)

                                    Spacer()

                                    Text(attr.formattedValue)
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundColor(theme.primaryText)

                                    HealthStatusPill(tier: attr.status, theme: theme)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()

                            if expanded {
                                Text(attr.plainExplanation)
                                    .font(.system(size: 11.5))
                                    .foregroundColor(theme.secondaryText)
                                    .padding(.leading, 22)
                                    .padding(.bottom, 4)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.vertical, 9)

                        if idx < drive.indicators.count - 1 {
                            Rectangle().fill(theme.hairline).frame(height: 1)
                        }
                    }
                }
            }
            .padding(18)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 18)

            // Saved Wear Snapshots List
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Saved Wear Snapshots")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text("\(viewModel.historyForSelectedDrive.count) recorded")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }

                VStack(spacing: 0) {
                    ForEach(Array(viewModel.historyForSelectedDrive.reversed().enumerated()), id: \.element.id) { idx, snap in
                        HStack(spacing: 12) {
                            Text(Self.dateTimeFormatter.string(from: snap.capturedAt))
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundColor(theme.secondaryText)
                            Spacer()
                            Text("Health \(snap.overallHealthRating)%")
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(theme.signalMint)
                            if let tbw = snap.totalBytesWritten {
                                Text(StorageFormatter.bytes(tbw))
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                    .foregroundColor(theme.primaryText)
                            }
                            if let temp = snap.temperatureCelsius {
                                Text("\(temp) °C")
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundColor(theme.secondaryText)
                            }
                        }
                        .padding(.vertical, 8)

                        if idx < viewModel.historyForSelectedDrive.count - 1 {
                            Rectangle().fill(theme.hairline).frame(height: 1)
                        }
                    }
                }
            }
            .padding(18)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 18)
        } else {
            emptyDriveCard(theme: theme)
        }
    }

    // MARK: - 4. ACTIVITY & SYSTEM PAGE (Top App Writers + Unified RAM Swap + Apple Silicon Runtime)

    private func activitySystemSection(theme: StudioTheme) -> some View {
        let rt = viewModel.runtime
        let writers = viewModel.topWriters
        let maxBytes = max(1, writers.map(\.bytesWritten).max() ?? 1)

        return VStack(alignment: .leading, spacing: 14) {
            // Unified Memory & Runtime Strip
            if let rt {
                HStack(spacing: 12) {
                    glassSummaryTile(
                        label: "Apple Silicon",
                        value: rt.chipBrand,
                        sub: "\(rt.cpuCoreCount) cores · \(rt.isArm64Native ? "Native arm64" : "Fallback")",
                        accent: theme.signalMint,
                        theme: theme
                    )
                    glassSummaryTile(
                        label: "Unified RAM",
                        value: StorageFormatter.bytes(rt.physicalRAMBytes, decimals: 0),
                        sub: "macOS \(rt.macOSVersion.isEmpty ? "13.0+" : rt.macOSVersion)",
                        accent: theme.systemBlueAccent,
                        theme: theme
                    )
                    glassSummaryTile(
                        label: "Swap Used",
                        value: StorageFormatter.bytes(rt.swapUsedBytes),
                        sub: rt.swapUsedBytes > 2_000_000_000 ? "High swap increases SSD wear" : "Healthy low swap pressure",
                        accent: rt.swapUsedBytes > 2_000_000_000 ? theme.amberWarn : theme.signalMint,
                        theme: theme
                    )
                    glassSummaryTile(
                        label: "System Uptime",
                        value: rt.formattedUptime,
                        sub: rt.isEmbeddedSmartctl ? "Built-in smartctl 7.5" : "Apple IOKit Native",
                        accent: theme.signalMint,
                        theme: theme
                    )
                }
            }

            // Top App Disk Writers List
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Top App Disk Writers (Since Launch)")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(theme.primaryText)
                        Text("Live read-only Darwin `libproc` inspection showing which running processes write the most to your SSD.")
                            .font(.system(size: 11))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                    Text("\(writers.count) active")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }

                if writers.isEmpty {
                    Text("No process write telemetry reported yet. Click Refresh to sample running processes.")
                        .font(.system(size: 12))
                        .foregroundColor(theme.secondaryText)
                        .padding(.vertical, 12)
                } else {
                    VStack(spacing: 10) {
                        ForEach(writers.prefix(12)) { proc in
                            let frac = Double(proc.bytesWritten) / Double(maxBytes)
                            VStack(spacing: 5) {
                                HStack {
                                    Text(proc.processName)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundColor(theme.primaryText)
                                    Text("PID \(proc.pid)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(theme.secondaryText)
                                    Spacer()
                                    Text(StorageFormatter.bytes(proc.bytesWritten))
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundColor(theme.signalMint)
                                }
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(theme.subtleTrackFill)
                                        Capsule()
                                            .fill(theme.signalMint.opacity(0.85))
                                            .frame(width: max(6, geo.size.width * CGFloat(frac)))
                                    }
                                }
                                .frame(height: 6)
                            }
                        }
                    }
                }
            }
            .padding(18)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 18)
        }
    }

    private func emptyDriveCard(theme: StudioTheme) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "internaldrive")
                .font(.system(size: 28))
                .foregroundColor(theme.secondaryText)
            Text("Loading SSD Telemetry…")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(theme.primaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(40)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 18)
    }

    // MARK: - Decode smartctl Sheet

    private func smartctlDecoderSheet(theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Decode Pasted `smartctl` Report")
                        .font(.system(size: 15, weight: .bold))
                    Text("Paste plain-text or JSON output from `smartctl -a disk0` to inspect any Mac's SSD safely offline.")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("Close") {
                    viewModel.isShowingSmartctlSheet = false
                }
            }

            TextEditor(text: $viewModel.pastedSmartctlText)
                .font(.system(size: 11.5, design: .monospaced))
                .frame(minHeight: 240)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.25), lineWidth: 1))

            HStack {
                Button("Load Sample NVMe Report") {
                    viewModel.loadSampleSmartctlIntoSheet()
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("Decode Report") {
                    viewModel.decodePastedSmartctlReport()
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.signalMint)
            }
        }
        .padding(20)
        .frame(width: 620, height: 400)
        .background(LiquidGlassBackdrop(isDark: theme.isDark))
    }

    // MARK: - Formatters

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    private static let dateTimeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm"
        return df
    }()
}
