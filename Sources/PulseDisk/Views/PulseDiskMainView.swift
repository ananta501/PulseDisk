import AppKit
import Charts
import PulseDiskCore
import SwiftUI

struct PulseDiskMainView: View {
    @ObservedObject var viewModel: PulseDiskViewModel

    var body: some View {
        let theme = StudioTheme(isDark: viewModel.effectiveIsDark)

        HStack(spacing: 0) {
            // Left Sidebar (Image 3 structure + Image 2 simplicity)
            PulseDiskLeftRail(viewModel: viewModel, theme: theme)

            // Main Content Stage (Image 3 Obsidian & Signal Mint aesthetic)
            VStack(spacing: 0) {
                topHeaderBar(theme: theme)
                mainStageViewport(theme: theme)
            }
            .frame(minWidth: 780, maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
        .frame(minWidth: 1000, maxWidth: .infinity, minHeight: 650, maxHeight: .infinity)
        .preferredColorScheme(viewModel.effectiveColorScheme)
        .sheet(isPresented: $viewModel.isShowingSmartctlSheet) {
            SmartctlImportSheet(viewModel: viewModel, theme: theme)
        }
        .sheet(isPresented: $viewModel.isShowingSettingsSheet) {
            PulseDiskSettingsAndAboutSheet(viewModel: viewModel, theme: theme)
        }
    }

    // MARK: - Calm Top Header Bar (Image 3)

    private func topHeaderBar(theme: StudioTheme) -> some View {
        ZStack {
            VisualEffectSurface(material: .headerView, blendingMode: .behindWindow)
            theme.headerTint

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(viewModel.activeSection.rawValue)
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(theme.primaryText)

                    if let drive = viewModel.selectedDrive {
                        Text("\(viewModel.activeSection.headerPrompt) · \(drive.model)")
                            .font(.system(size: 11))
                            .foregroundColor(theme.secondaryText)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                // Refresh Button (Image 3)
                Button {
                    viewModel.refreshTelemetry(recordToHistory: false, showToast: true)
                } label: {
                    Group {
                        if viewModel.isRefreshing {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                    }
                    .foregroundColor(theme.primaryText.opacity(0.85))
                    .frame(width: 30, height: 28)
                    .background(RoundedRectangle(cornerRadius: 7.5, style: .continuous).fill(theme.subtleTrackFill))
                    .overlay(RoundedRectangle(cornerRadius: 7.5, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Refresh S.M.A.R.T. & system telemetry (⌘R)")

                // Compact Theme Switcher (Auto | Light | Dark — Image 3)
                HStack(spacing: 2) {
                    ForEach(AppThemeMode.allCases) { mode in
                        let active = (viewModel.preferences.themeMode == mode)
                        Button {
                            viewModel.preferences.themeMode = mode
                        } label: {
                            Image(systemName: mode.icon)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(active ? theme.primaryText : theme.secondaryText)
                                .frame(width: 26, height: 22)
                                .background(
                                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                        .fill(active ? theme.activeSegmentFill : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("Theme: \(mode.menuTitle)")
                    }
                }
                .padding(3)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.subtleTrackFill))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

                // Unified Export & Tools Menu (Image 3 — keeps all features 1 click away without clutter!)
                Menu {
                    Button("Copy 2x Health Card PNG (⌘C)") {
                        viewModel.copyHealthCardPNGToClipboard()
                    }
                    Button("Save 2x Health Card PNG… (⇧⌘S)") {
                        viewModel.saveHealthCardPNGToDisk()
                    }
                    Divider()
                    Button("Copy Markdown Report (⇧⌘C)") {
                        viewModel.copyMarkdownReportToClipboard()
                    }
                    Button("Export Markdown Report… (⌘E)") {
                        viewModel.exportDiagnosticReportToDisk()
                    }
                    Divider()
                    Button("Log S.M.A.R.T. Snapshot (⌘S)") {
                        viewModel.logManualSnapshot()
                    }
                    Button("Decode Pasted smartctl… (⌘I)") {
                        viewModel.isShowingSmartctlSheet = true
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
                    .padding(.vertical, 5.5)
                    .background(RoundedRectangle(cornerRadius: 7.5, style: .continuous).fill(theme.subtleTrackFill))
                    .overlay(RoundedRectangle(cornerRadius: 7.5, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .pointingHandCursor()
            }
            .padding(.horizontal, 18)
        }
        .frame(height: 54)
        .overlay(alignment: .bottom) {
            Rectangle().fill(theme.hairline).frame(height: 1)
        }
    }

    // MARK: - Main Content Viewport

    private func mainStageViewport(theme: StudioTheme) -> some View {
        ZStack(alignment: .bottom) {
            theme.stageBase
                .ignoresSafeArea()

            if let drive = viewModel.selectedDrive {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 14) {
                        if let rt = viewModel.runtime {
                            ForEach(rt.installationAdvisories.filter(\.isWarning)) { adv in
                                advisoryBanner(adv: adv, theme: theme)
                            }
                        }

                        switch viewModel.activeSection {
                        case .health:
                            healthPageView(drive: drive, theme: theme)
                        case .speedTest:
                            speedTestPageView(drive: drive, theme: theme)
                        case .details:
                            detailsPageView(drive: drive, theme: theme)
                        case .activity:
                            activityPageView(drive: drive, theme: theme)
                        }
                    }
                    .padding(18)
                }
            }

            if let toast = viewModel.statusToast {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.signalMint)
                    Text(toast)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .liquidGlass(isDark: theme.isDark)
                .padding(.bottom, 14)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private func advisoryBanner(adv: InstallationAdvisory, theme: StudioTheme) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.shield.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(theme.amberWarn)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(adv.title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(theme.primaryText)
                Text(adv.explanation)
                    .font(.system(size: 11))
                    .foregroundColor(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button("Install Guide") {
                viewModel.openSettings(tab: .forceInstallGuide)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundColor(theme.signalMint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(theme.signalMint.opacity(0.14)))
            .pointingHandCursor()
        }
        .padding(13)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.amberWarn.opacity(0.35), lineWidth: 1))
    }

    // MARK: - Page 1: Health (Exact Image 3 Layout & Aesthetic!)

    private func healthPageView(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let proj = viewModel.currentProjection
        let primaryYears = proj.ratedRemainingYears ?? proj.industryRemainingYears
        let tierColor = theme.tierColor(drive.overallHealthTier)

        return VStack(alignment: .leading, spacing: 14) {
            // 1. Giant Score Hero Card + ECG Heartbeat Waveform (Image 3)
            HStack(alignment: .center, spacing: 26) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(drive.overallHealthRating)")
                        .font(.system(size: 60, weight: .heavy, design: .rounded))
                        .foregroundColor(tierColor)
                        .lineLimit(1)
                    Text("Health score out of 100")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(theme.secondaryText)
                }
                .frame(minWidth: 132, alignment: .leading)

                VStack(alignment: .leading, spacing: 6) {
                    Text(healthHeadline(for: drive))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(theme.primaryText)

                    Text(healthVerdictSubtitle(for: drive, projection: proj, primaryYears: primaryYears))
                        .font(.system(size: 12.5))
                        .foregroundColor(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    HeartbeatPulseWaveform(accent: tierColor)
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(22)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // 2. Unified 4-Column Metric Strip (Image 3)
            HStack(spacing: 0) {
                fourColMetricCell(
                    label: "Wear used",
                    value: drive.percentageUsed.map { "\($0)%" } ?? "N/A",
                    sub: "of rated endurance",
                    theme: theme
                )
                verticalStripDivider(theme: theme)
                fourColMetricCell(
                    label: "Data written",
                    value: drive.totalBytesWritten.map { StorageFormatter.bytes($0, decimals: 1) } ?? StorageFormatter.bytes(drive.bootBytesWritten, decimals: 1),
                    sub: drive.totalBytesWritten != nil ? "over its lifetime" : "since last boot",
                    theme: theme
                )
                verticalStripDivider(theme: theme)
                fourColMetricCell(
                    label: "Temperature",
                    value: drive.temperatureCelsius.map { "\($0) °C" } ?? "N/A",
                    sub: "safe up to \(viewModel.preferences.tempWarningCelsius) °C",
                    theme: theme
                )
                verticalStripDivider(theme: theme)
                fourColMetricCell(
                    label: "Free space",
                    value: String(format: "%.0f%%", drive.freeSpacePercent),
                    sub: "\(StorageFormatter.bytes(drive.availableCapacityBytes, decimals: 1)) of \(StorageFormatter.bytes(drive.totalCapacityBytes, decimals: 1))",
                    theme: theme
                )
            }
            .padding(.vertical, 16)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // 3. Bottom 2-Column Split: "How long it will last" + "Checks (5 of 5 passed)" (Image 3)
            HStack(alignment: .top, spacing: 14) {
                howLongItWillLastCard(drive: drive, proj: proj, primaryYears: primaryYears, theme: theme)
                checksSummaryCard(drive: drive, theme: theme)
            }
        }
    }

    private func howLongItWillLastCard(drive: DriveSnapshot, proj: LifespanProjection, primaryYears: Double, theme: StudioTheme) -> some View {
        let barFillRatio = min(1.0, max(0.06, primaryYears / 20.0))

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Text("How long it will last")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(theme.primaryText)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("at \(StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay))")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                    Text("wear-out: \(StorageFormatter.years(primaryYears)) ›")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.signalMint)
                }
            }

            // 0 -> 20 yrs Timeline Bar with "Typical Mac replacement (5-8 yrs)" marker (Image 3)
            VStack(alignment: .leading, spacing: 6) {
                GeometryReader { geo in
                    let w = geo.size.width
                    let macStart = w * (5.0 / 20.0)
                    let macWidth = w * (3.0 / 20.0)
                    ZStack(alignment: .leading) {
                        Text("Typical Mac replacement")
                            .font(.system(size: 10.5, weight: .medium).italic())
                            .foregroundColor(theme.secondaryText)
                            .offset(x: max(0, macStart - 10), y: -18)

                        // Base track
                        Capsule()
                            .fill(theme.subtleTrackFill)
                            .frame(height: 11)

                        // Signal Mint lifespan bar
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [theme.signalMint, theme.signalMint.opacity(0.45)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(12, w * CGFloat(barFillRatio)), height: 11)

                        // Typical Mac replacement hatched zone (5-8 yrs)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .strokeBorder(theme.primaryText.opacity(0.28), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                            .background(RoundedRectangle(cornerRadius: 3).fill(theme.primaryText.opacity(0.08)))
                            .frame(width: macWidth, height: 19)
                            .offset(x: macStart)

                        // Today marker tick
                        Rectangle()
                            .fill(theme.primaryText)
                            .frame(width: 2, height: 22)
                    }
                    .padding(.top, 18)
                }
                .frame(height: 44)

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
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundColor(theme.secondaryText)
            }

            Text(
                primaryYears >= 20
                    ? "Rated wear-out is more than \(primaryYears >= 50 ? "50" : "\(Int(primaryYears))") years away, far past the edge of this chart. The SSD won't be what retires this Mac."
                    : "At \(StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay)), rated endurance is projected to last \(StorageFormatter.years(primaryYears)) (extended flash ceiling: \(StorageFormatter.years(proj.enduranceCeilingRemainingYears)))."
            )
            .font(.system(size: 12))
            .foregroundColor(theme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)

            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    viewModel.showCalibrationControls.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: viewModel.showCalibrationControls ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9.5, weight: .bold))
                    Text("How this is estimated & calibrate")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundColor(theme.signalMint)
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            if viewModel.showCalibrationControls {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        compactRatePill("Lifetime Avg", proj.lifetimeBytesPerDay.map { StorageFormatter.gbPerDay(fromBytesPerDay: $0) } ?? "N/A", theme: theme)
                        compactRatePill("Boot Session", proj.bootSessionBytesPerDay.map { StorageFormatter.gbPerDay(fromBytesPerDay: $0) } ?? "N/A", theme: theme)
                        compactRatePill("Snapshot Δ", proj.snapshotTrendBytesPerDay.map { StorageFormatter.gbPerDay(fromBytesPerDay: $0) } ?? "2+ snaps", theme: theme)
                    }

                    Toggle("Custom Mac age (\(Int(viewModel.preferences.customOwnedDays)) days)", isOn: $viewModel.preferences.useCustomOwnedDays)
                        .font(.system(size: 11))
                    if viewModel.preferences.useCustomOwnedDays {
                        Slider(value: $viewModel.preferences.customOwnedDays, in: 14...2555, step: 15)
                    }

                    Toggle("What-if daily write pace (\(Int(viewModel.preferences.scenarioWriteGBPerDay)) GB/day)", isOn: $viewModel.preferences.useScenarioWriteOverride)
                        .font(.system(size: 11))
                    if viewModel.preferences.useScenarioWriteOverride {
                        Slider(value: $viewModel.preferences.scenarioWriteGBPerDay, in: 5...500, step: 5)
                    }
                }
                .padding(11)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
            }

            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
    }

    private func checksSummaryCard(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let checks = buildHealthChecks(drive: drive)
        let passedCount = checks.filter(\.passed).count

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Checks")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text("\(passedCount) of \(checks.count) passed")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(passedCount == checks.count ? theme.signalMint : theme.amberWarn)
            }

            VStack(spacing: 0) {
                ForEach(Array(checks.enumerated()), id: \.element.id) { idx, chk in
                    HStack(alignment: .top, spacing: 11) {
                        Image(systemName: chk.passed ? "checkmark" : "exclamationmark.triangle.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(chk.passed ? theme.signalMint : theme.amberWarn)
                            .frame(width: 16)
                            .padding(.top, 2)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(chk.title)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(theme.primaryText)
                            Text(chk.subtitle)
                                .font(.system(size: 11))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 10)

                    if idx < checks.count - 1 {
                        Rectangle().fill(theme.hairline).frame(height: 1)
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
    }

    // MARK: - Page 2: Speed Test (Image 2 Clean Bars + Workload Grid + Complete Test Results Table!)

    private func speedTestPageView(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let ratedTBW = viewModel.currentProjection.impliedRatedTBWBytes ?? viewModel.currentProjection.industryStandardTBWBytes
        let wearText = viewModel.benchmarkStressSize.wearImpactPercentText(ratedTBWBytes: ratedTBW)
        let activeResult = viewModel.lastBenchmarkResult

        return VStack(alignment: .leading, spacing: 14) {
            // Top Action & Config Strip (Image 2 style)
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Uncached Disk Speed Test")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Text("Direct `F_NOCACHE` file I/O in temporary cache · Wear impact: \(wearText) · Auto-cleaned immediately.")
                        .font(.system(size: 11))
                        .foregroundColor(theme.secondaryText)
                }

                Spacer()

                Button {
                    viewModel.chooseBenchmarkFolder()
                } label: {
                    Label(viewModel.benchmarkTargetDisplayName, systemImage: "folder")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(theme.primaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 7.5, style: .continuous).fill(theme.subtleTrackFill))
                        .overlay(RoundedRectangle(cornerRadius: 7.5, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isBenchmarkRunning)
                .pointingHandCursor()

                Picker("", selection: $viewModel.benchmarkStressSize) {
                    ForEach(BenchmarkStressSize.allCases) { size in
                        Text(size.displayTitle).tag(size)
                    }
                }
                .labelsHidden()
                .frame(width: 145)
                .disabled(viewModel.isBenchmarkRunning)

                Button {
                    if viewModel.isBenchmarkRunning {
                        viewModel.stopSpeedBenchmark()
                    } else {
                        viewModel.startSpeedBenchmark()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: viewModel.isBenchmarkRunning ? "stop.fill" : "play.fill")
                            .font(.system(size: 10.5, weight: .bold))
                        Text(viewModel.isBenchmarkRunning ? "Stop test" : "Run speed test")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(viewModel.isBenchmarkRunning ? .white : Color(red: 0.05, green: 0.14, blue: 0.09))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7.5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(viewModel.isBenchmarkRunning ? theme.brandAccent : theme.signalMint)
                    )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            if let err = viewModel.benchmarkErrorMessage {
                Text(err)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(theme.brandAccent)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(theme.brandAccent.opacity(0.12)))
            }

            // Image 2 Speed Panel (Status Box + 4 Crisp Horizontal Bars + 2x2 Workload Readiness Grid)
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Speed")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text("\(viewModel.benchmarkStressSize.displayTitle) · \(viewModel.benchmarkPhase.rawValue)")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }

                // Live Banner Box (Image 2)
                VStack(spacing: 6) {
                    if viewModel.isBenchmarkRunning {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Running \(viewModel.benchmarkPhase.rawValue)…")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(theme.primaryText)
                        }
                        ProgressView(value: viewModel.benchmarkProgress)
                            .progressViewStyle(.linear)
                            .tint(theme.signalMint)
                            .frame(maxWidth: 360)
                    } else if let res = activeResult {
                        HStack(spacing: 28) {
                            VStack(spacing: 2) {
                                Text(String(format: "%.0f MB/s", res.sequentialWriteMBps))
                                    .font(.system(size: 24, weight: .heavy, design: .monospaced))
                                    .foregroundColor(theme.signalMint)
                                Text("Sequential Write")
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.secondaryText)
                            }
                            Rectangle().fill(theme.hairline).frame(width: 1, height: 34)
                            VStack(spacing: 2) {
                                Text(String(format: "%.0f MB/s", res.sequentialReadMBps))
                                    .font(.system(size: 24, weight: .heavy, design: .monospaced))
                                    .foregroundColor(theme.systemBlueAccent)
                                Text("Sequential Read")
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.secondaryText)
                            }
                        }
                    } else {
                        Text("Not tested yet")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(theme.primaryText)
                        Text("Press Run speed test to measure real uncached read and write speed.")
                            .font(.system(size: 11.5))
                            .foregroundColor(theme.secondaryText)
                    }
                }
                .padding(.vertical, 18)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(theme.flatCardBorder, style: StrokeStyle(lineWidth: 1, dash: activeResult == nil ? [4, 3] : [])))

                // 4 Horizontal Speed Bars (Image 2 exact rows: Write, Read, 4K write, 4K read)
                VStack(spacing: 11) {
                    speedBarRow(label: "Write", mbps: viewModel.liveWriteMBps, maxScale: 7000, color: theme.signalMint, theme: theme)
                    speedBarRow(label: "Read", mbps: viewModel.liveReadMBps, maxScale: 7000, color: theme.systemBlueAccent, theme: theme)
                    speedBarRow(label: "4K write", mbps: viewModel.liveRandom4KWriteMBps, maxScale: 600, color: theme.signalMint.opacity(0.8), theme: theme)
                    speedBarRow(label: "4K read", mbps: viewModel.liveRandom4KReadMBps, maxScale: 300, color: theme.systemBlueAccent.opacity(0.8), theme: theme)
                }

                // 2x2 Workload Readiness Grid (Image 2 exact cards!)
                let readiness: [WorkloadReadinessItem] = activeResult?.workloadReadiness ?? [
                    WorkloadReadinessItem(id: "4k", title: "ProRes 4K60 editing", requirement: "220 MB/s read & write", passed: false),
                    WorkloadReadinessItem(id: "8k", title: "8K RAW video", requirement: "900 MB/s read & write", passed: false),
                    WorkloadReadinessItem(id: "xc", title: "Xcode & Docker builds", requirement: "1,500 MB/s read · 60 MB/s 4K", passed: false),
                    WorkloadReadinessItem(id: "llm", title: "Local 70B AI models", requirement: "2,500 MB/s read", passed: false)
                ]
                let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(readiness) { item in
                        HStack(alignment: .top, spacing: 9) {
                            Image(systemName: activeResult == nil ? "circle.dashed" : (item.passed ? "checkmark.circle.fill" : "xmark.circle.fill"))
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(activeResult == nil ? theme.secondaryText : (item.passed ? theme.signalMint : theme.amberWarn))
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(theme.primaryText)
                                Text(item.requirement)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundColor(theme.secondaryText)
                            }
                            Spacer()
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill.opacity(0.7)))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
                    }
                }
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // Dedicated Speed Test Results Table (User Requested!)
            speedTestResultsTable(theme: theme)
        }
    }

    private func speedTestResultsTable(theme: StudioTheme) -> some View {
        let timeFormatter: DateFormatter = {
            let f = DateFormatter()
            f.dateStyle = .none
            f.timeStyle = .medium
            return f
        }()

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Test Results Table")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text("\(viewModel.benchmarkHistory.count) run(s) recorded")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(theme.secondaryText)
            }

            VStack(spacing: 0) {
                // Header Row
                HStack(spacing: 8) {
                    Text("Time").frame(width: 72, alignment: .leading)
                    Text("Volume").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Size").frame(width: 60, alignment: .trailing)
                    Text("Write").frame(width: 86, alignment: .trailing)
                    Text("Read").frame(width: 86, alignment: .trailing)
                    Text("4K W/R").frame(width: 100, alignment: .trailing)
                    Text("Thermal").frame(width: 72, alignment: .trailing)
                }
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundColor(theme.sectionHeaderText)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(theme.subtleTrackFill)

                if viewModel.benchmarkHistory.isEmpty {
                    Text("Run a speed test above to populate the comparison table across internal or external drives.")
                        .font(.system(size: 11.5))
                        .foregroundColor(theme.secondaryText)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .center)
                } else {
                    ForEach(Array(viewModel.benchmarkHistory.enumerated()), id: \.element.id) { idx, run in
                        HStack(spacing: 8) {
                            Text(timeFormatter.string(from: run.timestamp))
                                .frame(width: 72, alignment: .leading)
                            Text(run.targetVolumeName)
                                .fontWeight(.semibold)
                                .foregroundColor(theme.primaryText)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(run.stressSizeMB) MB")
                                .frame(width: 60, alignment: .trailing)
                            Text(String(format: "%.0f MB/s", run.sequentialWriteMBps))
                                .foregroundColor(theme.signalMint)
                                .fontWeight(.bold)
                                .frame(width: 86, alignment: .trailing)
                            Text(String(format: "%.0f MB/s", run.sequentialReadMBps))
                                .foregroundColor(theme.systemBlueAccent)
                                .fontWeight(.bold)
                                .frame(width: 86, alignment: .trailing)
                            Text(String(format: "%.0f / %.0f", run.random4KWriteMBps, run.random4KReadMBps))
                                .frame(width: 100, alignment: .trailing)
                            Text(
                                (run.startTempCelsius != nil && run.endTempCelsius != nil)
                                    ? "\(run.startTempCelsius!)→\(run.endTempCelsius!)°C"
                                    : "—"
                            )
                            .frame(width: 72, alignment: .trailing)
                        }
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)

                        if idx < viewModel.benchmarkHistory.count - 1 {
                            Rectangle().fill(theme.hairline).frame(height: 1)
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
    }

    // MARK: - Page 3: Details (S.M.A.R.T. Table + Snapshots + smartctl Decoder)

    private func detailsPageView(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let history = viewModel.historyForSelectedDrive
        return VStack(alignment: .leading, spacing: 14) {
            // Hardware Identity + Quick Actions Strip
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(drive.model) (/dev/\(drive.bsdName))")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Text("Serial: \(drive.redactedSerial(hideSerial: viewModel.preferences.hideSerialNumbers)) · FW: \(drive.firmware.isEmpty ? "System" : drive.firmware) · Bus: \(drive.interconnect) · Engine: \(drive.source.badgeTitle)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    viewModel.logManualSnapshot()
                } label: {
                    Label("Log Snapshot", systemImage: "clock.badge.checkmark")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 7.5).fill(theme.subtleTrackFill))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    viewModel.isShowingSmartctlSheet = true
                } label: {
                    Label("Decode smartctl…", systemImage: "terminal")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(theme.signalMint)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 7.5).fill(theme.signalMint.opacity(0.14)))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // Categorized Inline-Expandable S.M.A.R.T. Table
            ForEach(IndicatorCategory.allCases, id: \.rawValue) { cat in
                let group = drive.indicators.filter { $0.category == cat }
                if !group.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(cat.displayTitle)
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(theme.sectionHeaderText)

                        VStack(spacing: 0) {
                            ForEach(Array(group.enumerated()), id: \.element.id) { idx, ind in
                                let isExpanded = (viewModel.expandedIndicatorID == ind.id)
                                VStack(alignment: .leading, spacing: 0) {
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.16)) {
                                            viewModel.expandedIndicatorID = isExpanded ? nil : ind.id
                                        }
                                    } label: {
                                        HStack(spacing: 12) {
                                            Circle()
                                                .fill(theme.tierColor(ind.status))
                                                .frame(width: 7, height: 7)

                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(ind.name)
                                                    .font(.system(size: 12.5, weight: .semibold))
                                                    .foregroundColor(theme.primaryText)
                                                if let delta = ind.deltaText {
                                                    Text(delta)
                                                        .font(.system(size: 10))
                                                        .foregroundColor(theme.signalMint)
                                                }
                                            }

                                            Spacer()

                                            Text(ind.formattedValue)
                                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                                .foregroundColor(theme.primaryText)

                                            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundColor(theme.secondaryText)
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .pointingHandCursor()

                                    if isExpanded {
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(ind.plainExplanation)
                                                .font(.system(size: 11.5))
                                                .foregroundColor(theme.primaryText.opacity(0.9))
                                            if let note = ind.technicalNote {
                                                Text(note)
                                                    .font(.system(size: 11))
                                                    .foregroundColor(theme.secondaryText)
                                            }
                                            Text("Guidance: \(ind.recommendation)")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundColor(theme.signalMint)
                                        }
                                        .padding(.horizontal, 32)
                                        .padding(.bottom, 12)
                                    }
                                }
                                .background(isExpanded ? theme.signalMint.opacity(theme.isDark ? 0.08 : 0.06) : Color.clear)

                                if idx < group.count - 1 {
                                    Rectangle().fill(theme.hairline).frame(height: 1)
                                }
                            }
                        }
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.elevatedCardFill))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
                    }
                }
            }

            // Snapshot Trend Chart
            VStack(alignment: .leading, spacing: 10) {
                Text("Saved S.M.A.R.T. Snapshots (\(history.count))")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(theme.primaryText)

                if #available(macOS 13.0, *), history.count >= 2 {
                    Chart(history) { item in
                        LineMark(x: .value("Time", item.capturedAt), y: .value("Health", item.overallHealthRating))
                            .foregroundStyle(theme.signalMint)
                        PointMark(x: .value("Time", item.capturedAt), y: .value("Health", item.overallHealthRating))
                            .foregroundStyle(theme.signalMint)
                    }
                    .chartYScale(domain: 0...100)
                    .frame(height: 140)
                } else {
                    Text("Click Log Snapshot (`⌘S`) over time to track long-term health and exact per-SSD daily write deltas.")
                        .font(.system(size: 11.5))
                        .foregroundColor(theme.secondaryText)
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
        }
    }

    // MARK: - Page 4: Activity (Top Running App Disk Writers & Unified RAM Swap)

    private func activityPageView(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if let rt = viewModel.runtime {
                HStack(spacing: 0) {
                    fourColMetricCell(label: "Processor", value: rt.chipBrand, sub: "\(rt.cpuCoreCount) cores · macOS \(rt.macOSVersion)", theme: theme)
                    verticalStripDivider(theme: theme)
                    fourColMetricCell(label: "Time since boot", value: rt.formattedUptime, sub: "Darwin kern.boottime", theme: theme)
                    verticalStripDivider(theme: theme)
                    fourColMetricCell(label: "Unified RAM", value: StorageFormatter.bytes(rt.physicalRAMBytes, decimals: 0), sub: "Swap used: \(StorageFormatter.bytes(rt.swapUsedBytes))", theme: theme)
                    verticalStripDivider(theme: theme)
                    fourColMetricCell(label: "Active writes", value: StorageFormatter.bytes(rt.sumProcessBytesWritten), sub: "running user processes", theme: theme)
                }
                .padding(.vertical, 16)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevatedCardFill))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Top Running App Disk Writers")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text("Read-only via Darwin `proc_pid_rusage`")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }

                VStack(spacing: 0) {
                    ForEach(Array(viewModel.topWriters.prefix(15).enumerated()), id: \.element.id) { idx, proc in
                        HStack(spacing: 10) {
                            Text(proc.processName)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(theme.primaryText)
                                .lineLimit(1)
                            Text("PID \(proc.pid)")
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(theme.secondaryText)
                            Spacer()
                            Text("\(StorageFormatter.bytes(proc.bytesRead)) read")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(theme.secondaryText)
                                .frame(width: 115, alignment: .trailing)
                            Text("\(StorageFormatter.bytes(proc.bytesWritten)) written")
                                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                .foregroundColor(theme.signalMint)
                                .frame(width: 135, alignment: .trailing)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)

                        if idx < min(15, viewModel.topWriters.count) - 1 {
                            Rectangle().fill(theme.hairline).frame(height: 1)
                        }
                    }
                }
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.elevatedCardFill))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
            }
        }
    }

    // MARK: - Helpers

    private struct HealthCheckRowItem: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let passed: Bool
    }

    private func buildHealthChecks(drive: DriveSnapshot) -> [HealthCheckRowItem] {
        let noCrit = (drive.criticalWarningBits ?? 0) == 0
        let sparePct = drive.availableSparePercent ?? 100
        let spareThresh = drive.availableSpareThresholdPercent ?? 10
        let spareOk = sparePct >= spareThresh
        let mediaErr = drive.mediaAndIntegrityErrors ?? 0
        let temp = drive.temperatureCelsius
        let tempWarn = viewModel.preferences.tempWarningCelsius
        let tempOk = (temp ?? 35) < tempWarn
        let freePct = drive.freeSpacePercent
        let freeWarn = viewModel.preferences.freeSpaceWarningPercent
        let freeOk = freePct >= freeWarn

        return [
            HealthCheckRowItem(
                id: "crit",
                title: noCrit ? "No critical warnings" : "Critical warning flag active",
                subtitle: noCrit ? "The controller reports no alarms." : "Immediate backup recommended.",
                passed: noCrit
            ),
            HealthCheckRowItem(
                id: "spare",
                title: "Spare blocks at \(sparePct)%",
                subtitle: spareOk ? "Reserve flash for replacing worn cells is full." : "Reserve blocks are below threshold (\(spareThresh)%).",
                passed: spareOk
            ),
            HealthCheckRowItem(
                id: "media",
                title: "\(mediaErr) media errors",
                subtitle: mediaErr == 0 ? "No data has failed an integrity check." : "Uncorrectable flash errors detected — back up soon.",
                passed: mediaErr == 0
            ),
            HealthCheckRowItem(
                id: "temp",
                title: temp.map { "\($0) °C" } ?? "Normal temperature",
                subtitle: tempOk ? "Well below the \(tempWarn) °C warning level." : "Running above the \(tempWarn) °C warning threshold.",
                passed: tempOk
            ),
            HealthCheckRowItem(
                id: "free",
                title: String(format: "%.0f%% free", freePct),
                subtitle: freeOk ? "Above the \(Int(freeWarn))% needed for clean wear-levelling." : "Below \(Int(freeWarn))% — free up space to cut write amplification.",
                passed: freeOk
            )
        ]
    }

    private func healthHeadline(for drive: DriveSnapshot) -> String {
        switch drive.overallHealthTier {
        case .ok: return "Your SSD is in excellent shape."
        case .warning: return "Your SSD has a minor warning to review."
        case .preFail: return "Early degradation detected — back up soon."
        case .failed: return "Critical drive fault — back up immediately."
        case .unknown: return "Basic storage telemetry active."
        }
    }

    private func healthVerdictSubtitle(for drive: DriveSnapshot, projection: LifespanProjection, primaryYears: Double) -> String {
        let pace = StorageFormatter.gbPerDay(fromBytesPerDay: projection.effectiveBytesPerDay)
        if drive.overallHealthTier == .ok {
            if primaryYears >= 20 {
                return "No faults found. At your usual \(pace), it will outlast this Mac by decades."
            }
            return "No faults found. At your usual \(pace), rated endurance is projected for \(StorageFormatter.years(primaryYears))."
        }
        return drive.findings.first?.detail ?? "Inspect the Checks and Details tabs for recommended actions."
    }

    private func fourColMetricCell(label: String, value: String, sub: String, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(theme.secondaryText)
            Text(value)
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundColor(theme.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub)
                .font(.system(size: 10.5))
                .foregroundColor(theme.secondaryText)
                .lineLimit(1)
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func verticalStripDivider(theme: StudioTheme) -> some View {
        Rectangle().fill(theme.hairline).frame(width: 1, height: 48)
    }

    private func compactRatePill(_ label: String, _ value: String, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(theme.secondaryText)
            Text(value)
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .foregroundColor(theme.primaryText)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(theme.elevatedCardFill))
    }

    private func speedBarRow(label: String, mbps: Double, maxScale: Double, color: Color, theme: StudioTheme) -> some View {
        let ratio = min(1.0, max(0.0, mbps / maxScale))
        return HStack(spacing: 14) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(theme.primaryText)
                .frame(width: 68, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.subtleTrackFill)
                    if ratio > 0 {
                        Capsule()
                            .fill(color)
                            .frame(width: max(8, geo.size.width * CGFloat(ratio)))
                            .animation(.easeOut(duration: 0.16), value: ratio)
                    }
                }
            }
            .frame(height: 8)

            Text(mbps > 0 ? String(format: "%.0f MB/s", mbps) : "— MB/s")
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(mbps > 0 ? theme.primaryText : theme.secondaryText)
                .frame(width: 86, alignment: .trailing)
        }
        .frame(height: 20)
    }
}

// MARK: - Sheet: Decode Pasted `smartctl -a` or JSON Output (`⌘I`)

private struct SmartctlImportSheet: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Decode `smartctl` Report (Plain Text or `--json=c`)")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
                Button("Load Sample") {
                    viewModel.loadSampleSmartctlIntoSheet()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Text("Paste the output of `smartctl -a /dev/disk0` or `smartctl --json=c -a /dev/disk0` from any Mac or server. Everything stays 100% offline on your Mac.")
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)

            TextEditor(text: $viewModel.pastedSmartctlText)
                .font(.system(size: 11.5, design: .monospaced))
                .frame(minHeight: 240)
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1))

            HStack {
                Button("Cancel") {
                    viewModel.isShowingSmartctlSheet = false
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Decode & Analyze") {
                    viewModel.decodePastedSmartctlReport()
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.pastedSmartctlText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 620, height: 400)
    }
}
