import AppKit
import Charts
import PulseDiskCore
import SwiftUI

struct PulseDiskMainView: View {
    @ObservedObject var viewModel: PulseDiskViewModel

    var body: some View {
        let theme = StudioTheme(isDark: viewModel.effectiveIsDark)

        HStack(spacing: 0) {
            // ZONE 1: Frosted Left Rail
            PulseDiskLeftRail(viewModel: viewModel, theme: theme)

            // ZONE 2: Unified Frosted Header + Serene Diagnostic Stage
            VStack(spacing: 0) {
                atelierTopHeader(theme: theme)
                centerStageViewport(theme: theme)
            }
            .frame(minWidth: 760, maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            // ZONE 3: Settled Right Inspector Sheet
            PulseDiskInspectorSidebar(viewModel: viewModel, theme: theme)
        }
        .frame(minWidth: 1264, maxWidth: .infinity, minHeight: 680, maxHeight: .infinity)
        .preferredColorScheme(viewModel.effectiveColorScheme)
        .sheet(isPresented: $viewModel.isShowingSmartctlSheet) {
            SmartctlImportSheet(viewModel: viewModel, theme: theme)
        }
        .sheet(isPresented: $viewModel.isShowingSettingsSheet) {
            PulseDiskSettingsSheet(viewModel: viewModel, theme: theme)
        }
    }

    // MARK: - Single Unified Frosted Top Header with Specular Liquid Glass Islands

    private func atelierTopHeader(theme: StudioTheme) -> some View {
        ZStack {
            VisualEffectSurface(material: .headerView, blendingMode: .behindWindow)
            theme.headerTint

            HStack(spacing: 8) {
                // Liquid Glass 5-Section Navigation Island
                HStack(spacing: 2) {
                    ForEach(DashboardSection.allCases) { section in
                        let isSelected = (viewModel.activeSection == section)
                        Button {
                            viewModel.activeSection = section
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: section.icon)
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text(section.rawValue)
                                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4.5)
                            .foregroundColor(isSelected ? theme.activeToolPillText : theme.primaryText.opacity(0.85))
                            .background(
                                Capsule()
                                    .fill(isSelected ? theme.activeToolPillFill : Color.clear)
                            )
                        }
                        .buttonStyle(.plain)
                        .fixedSize()
                        .pointingHandCursor()
                        .help("\(section.rawValue) (⌘\(section.shortcutDigit))")
                    }
                }
                .padding(.horizontal, 4.5)
                .padding(.vertical, 3.5)
                .liquidGlass(isDark: theme.isDark)
                .fixedSize()

                Spacer(minLength: 8)

                // Wnapper-Style Drag Card, Copy Card & Save PNG Liquid Glass Island
                HStack(spacing: 4) {
                    HStack(spacing: 4) {
                        Image(systemName: "hand.draw")
                            .font(.system(size: 10, weight: .semibold))
                        Text("Drag Card")
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .foregroundColor(theme.primaryText.opacity(0.86))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4.5)
                    .background(Capsule().fill(theme.subtleTrackFill))
                    .fixedSize()
                    .pointingHandCursor()
                    .onDrag { viewModel.makeDragCardItemProvider() }
                    .help("Drag redacted 2x PNG Health Card directly into Discord, Slack, Mail, or Finder")

                    Button {
                        viewModel.copyHealthCardPNGToClipboard()
                    } label: {
                        Text("Copy Card")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(theme.primaryText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4.5)
                    }
                    .buttonStyle(.plain)
                    .fixedSize()
                    .pointingHandCursor()
                    .help("Copy 2x Retina SSD Health Card PNG to clipboard (⌘C)")

                    Button {
                        viewModel.saveHealthCardPNGToDisk()
                    } label: {
                        Text("Save PNG")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .background(
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                Color(red: 0.99, green: 0.22, blue: 0.32),
                                                Color(red: 0.90, green: 0.12, blue: 0.26)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .shadow(color: theme.brandAccent.opacity(0.32), radius: 5, y: 2)
                            )
                    }
                    .buttonStyle(.plain)
                    .fixedSize()
                    .pointingHandCursor()
                    .help("Save 2x Retina SSD Health Card PNG (⇧⌘S)")
                }
                .padding(.horizontal, 4.5)
                .padding(.vertical, 3.5)
                .liquidGlass(isDark: theme.isDark)
                .fixedSize()
            }
            .padding(.horizontal, 12)
        }
        .frame(height: 50)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)
        }
    }

    // MARK: - Center Stage Viewport

    private func centerStageViewport(theme: StudioTheme) -> some View {
        ZStack(alignment: .bottom) {
            theme.stageBase
                .ignoresSafeArea()

            if let drive = viewModel.selectedDrive {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 14) {
                        driveIdentityHeroBanner(drive: drive, theme: theme)

                        switch viewModel.activeSection {
                        case .overview:
                            overviewContent(drive: drive, theme: theme)
                        case .trajectory:
                            trajectoryContent(drive: drive, theme: theme)
                        case .smartTable:
                            smartIndicatorsContent(drive: drive, theme: theme)
                        case .writersAndSwap:
                            writersAndSwapContent(drive: drive, theme: theme)
                        case .trendsAndGuide:
                            trendsAndVideoGuideContent(drive: drive, theme: theme)
                        }
                    }
                    .padding(18)
                }
            }

            if let toast = viewModel.statusToast {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.emeraldOk)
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

    // MARK: - Shared Drive Hero Identity Banner

    private func driveIdentityHeroBanner(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if drive.isReferenceProfile {
                HStack(spacing: 7) {
                    Image(systemName: "play.rectangle.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(theme.systemBlueAccent)
                    Text("Created Tech Video Reference Profile (`youtube.com/watch?v=r9MXWjpO7Ao`) — Click your Mac drive in the left rail anytime to return to live hardware.")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.systemBlueAccent.opacity(0.14)))
            }

            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(theme.tierColor(drive.overallHealthTier).opacity(0.14))
                        .frame(width: 44, height: 44)
                    Image(systemName: drive.isInternal ? "internaldrive.fill" : "externaldrive.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(theme.tierColor(drive.overallHealthTier))
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(drive.model)
                            .font(.system(size: 16.5, weight: .bold))
                            .foregroundColor(theme.primaryText)
                        HealthStatusPill(tier: drive.overallHealthTier, theme: theme)
                    }

                    Text("\(drive.volumeName) (/dev/\(drive.bsdName)) · Serial \(drive.redactedSerial(hideSerial: viewModel.preferences.hideSerialNumbers)) · FW \(drive.firmware.isEmpty ? "System" : drive.firmware) · \(drive.interconnect)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                        .lineLimit(1)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text(drive.source.badgeTitle)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.systemBlueAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(theme.systemBlueAccent.opacity(0.13)))

                    Text(drive.completeness.displayTitle)
                        .font(.system(size: 10))
                        .foregroundColor(theme.secondaryText)
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
    }

    // MARK: - Tab 1: Overview (DriveDx 3 Gauges + Trajectory Headline + Capacity + Findings)

    private func overviewContent(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let proj = viewModel.currentProjection
        return VStack(alignment: .leading, spacing: 14) {
            // 3 DriveDx Signature Circular Gauges
            HStack(spacing: 12) {
                CircularMetricGauge(
                    title: "Overall Health",
                    valueText: "\(drive.overallHealthRating)%",
                    subtitle: drive.overallHealthTier == .ok ? "Zero pre-fail or integrity faults" : drive.overallHealthTier.displayTitle,
                    progress: Double(drive.overallHealthRating) / 100.0,
                    accent: theme.tierColor(drive.overallHealthTier),
                    badge: drive.overallHealthTier.shortBadge,
                    theme: theme
                )

                CircularMetricGauge(
                    title: "SSD Lifetime Left",
                    valueText: drive.ssdLifetimeLeftPercent.map { "\($0)%" } ?? "N/A",
                    subtitle: drive.lifetimeLevel.plainSummary,
                    progress: Double(drive.ssdLifetimeLeftPercent ?? 100) / 100.0,
                    accent: drive.lifetimeLevel == .good ? theme.emeraldOk : (drive.lifetimeLevel == .average ? theme.systemBlueAccent : theme.amberWarn),
                    badge: drive.lifetimeLevel.displayTitle,
                    theme: theme
                )

                CircularMetricGauge(
                    title: "Thermal & Space",
                    valueText: "\(drive.thermalAndSpaceRating)%",
                    subtitle: drive.temperatureCelsius.map { "\($0) °C · \(String(format: "%.0f%%", drive.freeSpacePercent)) free headroom" }
                        ?? "\(String(format: "%.0f%%", drive.freeSpacePercent)) APFS free headroom",
                    progress: Double(drive.thermalAndSpaceRating) / 100.0,
                    accent: drive.thermalAndSpaceRating >= 85 ? theme.emeraldOk : theme.amberWarn,
                    badge: drive.temperatureCelsius.map { "\($0)°C" } ?? "APFS",
                    theme: theme
                )
            }

            // Created Tech Trajectory Summary Banner
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Image(systemName: "hourglass.bottomhalf.filled")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(theme.brandAccent)
                        Text("SSD LIFESPAN TRAJECTORY")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.5)
                            .foregroundColor(theme.sectionHeaderText)
                    }

                    Text(proj.plainHeadline)
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundColor(theme.primaryText)

                    Text(proj.plainExplanation)
                        .font(.system(size: 11.5))
                        .foregroundColor(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Button {
                    viewModel.activeSection = .trajectory
                } label: {
                    Text("Open Calculator →")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(theme.systemBlueAccent)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(theme.systemBlueAccent.opacity(0.13)))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // APFS Free Space & Write-Amplification Bar
            capacityAndTrafficRow(drive: drive, proj: proj, theme: theme)

            // DriveDx Problems Summary & Actionable Diagnosis Cards
            findingsSection(drive: drive, theme: theme)
        }
    }

    private func capacityAndTrafficRow(drive: DriveSnapshot, proj: LifespanProjection, theme: StudioTheme) -> some View {
        let usedRatio = drive.totalCapacityBytes > 0
            ? Double(drive.usedCapacityBytes) / Double(drive.totalCapacityBytes)
            : 0.3
        let lowSpace = drive.freeSpacePercent < viewModel.preferences.freeSpaceWarningPercent

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("APFS STORAGE & WRITE-AMPLIFICATION GUARD")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(theme.sectionHeaderText)
                    Spacer()
                    Text("\(StorageFormatter.bytes(drive.availableCapacityBytes)) free of \(StorageFormatter.bytes(drive.totalCapacityBytes))")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(lowSpace ? theme.amberWarn : theme.primaryText)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(theme.subtleTrackFill)
                        Capsule()
                            .fill(lowSpace ? theme.amberWarn : theme.systemBlueAccent)
                            .frame(width: max(8, geo.size.width * CGFloat(min(1.0, usedRatio))))
                    }
                }
                .frame(height: 9)

                Text("Keeping ≥15% free space gives the SSD controller room for wear-leveling without extra block erasures.")
                    .font(.system(size: 10.5))
                    .foregroundColor(theme.secondaryText)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            VStack(alignment: .leading, spacing: 6) {
                Text("WORKLOAD SNAPSHOT")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.5)
                    .foregroundColor(theme.sectionHeaderText)

                HStack(spacing: 16) {
                    statColumn(
                        label: "Total Written",
                        value: drive.totalBytesWritten.map { StorageFormatter.bytes($0) } ?? StorageFormatter.bytes(drive.bootBytesWritten),
                        sub: drive.totalBytesWritten != nil ? "Lifetime SMART" : "Boot Session",
                        theme: theme
                    )
                    statColumn(
                        label: "Daily Write Pace",
                        value: StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay),
                        sub: proj.effectiveBasisLabel,
                        theme: theme
                    )
                    statColumn(
                        label: "Mac Swap Used",
                        value: viewModel.runtime.map { StorageFormatter.bytes($0.swapUsedBytes) } ?? "0 B",
                        sub: viewModel.runtime.map { "Uptime \($0.formattedUptime)" } ?? "Live",
                        theme: theme
                    )
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
        }
    }

    private func findingsSection(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DIAGNOSTIC SUMMARY & RECOMMENDATIONS")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.5)
                .foregroundColor(theme.sectionHeaderText)

            if drive.findings.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(theme.emeraldOk)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No Drive Health Issues Detected")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(theme.primaryText)
                        Text("All monitored S.M.A.R.T. wear, spare block, integrity, thermal, and free-space checks are within healthy operating margins.")
                            .font(.system(size: 11))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                }
                .padding(13)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.elevatedCardFill))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
            } else {
                ForEach(drive.findings) { finding in
                    let color = theme.tierColor(finding.severity)
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: finding.severity == .unknown ? "info.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(color)
                            .padding(.top, 2)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(finding.title)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(theme.primaryText)
                            Text(finding.detail)
                                .font(.system(size: 11))
                                .foregroundColor(theme.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("Recommended Action: \(finding.actionStep)")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(color)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                    }
                    .padding(13)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.elevatedCardFill))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(color.opacity(0.28), lineWidth: 1))
                }
            }
        }
    }

    // MARK: - Tab 2: Lifespan Trajectory Calculator (Created Tech 3-Model Breakdown)

    private func trajectoryContent(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let proj = viewModel.currentProjection
        let written = drive.totalBytesWritten ?? drive.bootBytesWritten
        let ratedTarget = proj.impliedRatedTBWBytes ?? proj.industryStandardTBWBytes
        let ceilingTarget = proj.enduranceCeilingTBWBytes

        return VStack(alignment: .leading, spacing: 14) {
            // 3 Horizon Cards
            HStack(spacing: 12) {
                horizonCard(
                    badge: "MODEL A · SMART RATED WEAR",
                    title: proj.ratedRemainingYears.map { StorageFormatter.years($0) } ?? StorageFormatter.years(proj.industryRemainingYears),
                    subtitle: "Remaining until 100% manufacturer wear rating (\(StorageFormatter.bytes(ratedTarget, decimals: 0)) implied budget)",
                    accent: theme.emeraldOk,
                    theme: theme
                )
                horizonCard(
                    badge: "MODEL B · INDUSTRY TBW SPEC",
                    title: StorageFormatter.years(proj.industryRemainingYears),
                    subtitle: "Remaining against standard \(StorageFormatter.bytes(proj.industryStandardTBWBytes, decimals: 0)) warranty-class TBW",
                    accent: theme.systemBlueAccent,
                    theme: theme
                )
                horizonCard(
                    badge: "MODEL C · 2 PB+ TORTURE HORIZON",
                    title: StorageFormatter.years(proj.enduranceCeilingRemainingYears),
                    subtitle: "Created Tech real-world flash ceiling (\(StorageFormatter.bytes(ceilingTarget, decimals: 1)) before typical NAND exhaustion)",
                    accent: theme.brandAccent,
                    theme: theme
                )
            }

            // Endurance Progress Bar Visualization
            VStack(alignment: .leading, spacing: 10) {
                Text("CUMULATIVE WRITES VS. RATED & REAL-WORLD ENDURANCE HORIZONS")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.5)
                    .foregroundColor(theme.sectionHeaderText)

                enduranceBarRow(
                    label: "100% Rated Design Budget (\(StorageFormatter.bytes(ratedTarget, decimals: 0)))",
                    currentBytes: written,
                    targetBytes: ratedTarget,
                    color: theme.emeraldOk,
                    theme: theme
                )

                enduranceBarRow(
                    label: "Real-World Endurance Ceiling (\(StorageFormatter.bytes(ceilingTarget, decimals: 1)))",
                    currentBytes: written,
                    targetBytes: ceilingTarget,
                    color: theme.systemBlueAccent,
                    theme: theme
                )
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // Daily Write Rate Comparison (Created Tech Video's Methods Side-by-Side)
            VStack(alignment: .leading, spacing: 10) {
                Text("HOW MUCH DATA DO YOU WRITE PER DAY? (3-METHOD COMPARISON)")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.5)
                    .foregroundColor(theme.sectionHeaderText)

                HStack(spacing: 12) {
                    methodRateCard(
                        method: "1. Lifetime SMART Avg",
                        rate: proj.lifetimeBytesPerDay.map { StorageFormatter.gbPerDay(fromBytesPerDay: $0) } ?? "Needs SMART TBW",
                        detail: "Total Data Written ÷ \(proj.activeDaysSourceLabel). Smooths out heavy & light months.",
                        theme: theme
                    )
                    methodRateCard(
                        method: "2. Current Boot Session",
                        rate: proj.bootSessionBytesPerDay.map { StorageFormatter.gbPerDay(fromBytesPerDay: $0) } ?? "N/A",
                        detail: "Bytes Written Since Boot ÷ Uptime (\(viewModel.runtime?.formattedUptime ?? "live")). Mirrors Activity Monitor + System Report.",
                        theme: theme
                    )
                    methodRateCard(
                        method: "3. Per-SSD Snapshot Delta",
                        rate: proj.snapshotTrendBytesPerDay.map { StorageFormatter.gbPerDay(fromBytesPerDay: $0) } ?? "Log 2+ snapshots",
                        detail: "Exact SMART delta on THIS physical SSD — eliminates external drive noise noted in the video!",
                        theme: theme
                    )
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
        }
    }

    // MARK: - Tab 3: Interactive S.M.A.R.T. Health Indicators (DriveDx Style)

    private func smartIndicatorsContent(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(IndicatorCategory.allCases, id: \.rawValue) { cat in
                let group = drive.indicators.filter { $0.category == cat }
                if !group.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(cat.displayTitle.uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.5)
                            .foregroundColor(theme.sectionHeaderText)

                        VStack(spacing: 1) {
                            ForEach(group) { ind in
                                let isSelected = (viewModel.selectedIndicator?.id == ind.id)
                                Button {
                                    viewModel.selectedIndicatorID = ind.id
                                } label: {
                                    HStack(spacing: 12) {
                                        Circle()
                                            .fill(theme.tierColor(ind.status))
                                            .frame(width: 7, height: 7)

                                        VStack(alignment: .leading, spacing: 2) {
                                            HStack(spacing: 6) {
                                                Text(ind.name)
                                                    .font(.system(size: 12, weight: .semibold))
                                                    .foregroundColor(theme.primaryText)
                                                if ind.isPreFailCritical {
                                                    Text("PRE-FAIL")
                                                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                                        .foregroundColor(theme.brandAccent)
                                                        .padding(.horizontal, 4.5)
                                                        .padding(.vertical, 1)
                                                        .background(Capsule().fill(theme.brandAccent.opacity(0.14)))
                                                }
                                            }
                                            if let delta = ind.deltaText {
                                                Text(delta)
                                                    .font(.system(size: 10, weight: .medium))
                                                    .foregroundColor(theme.systemBlueAccent)
                                            }
                                        }

                                        Spacer()

                                        // DriveDx-style Health Proximity Bar
                                        HStack(spacing: 6) {
                                            ZStack(alignment: .leading) {
                                                Capsule()
                                                    .fill(theme.subtleTrackFill)
                                                    .frame(width: 68, height: 6)
                                                Capsule()
                                                    .fill(theme.tierColor(ind.status))
                                                    .frame(width: max(6, 68 * CGFloat(ind.healthScore) / 100.0), height: 6)
                                            }
                                            Text("\(ind.healthScore)%")
                                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                                .foregroundColor(theme.secondaryText)
                                                .frame(width: 34, alignment: .trailing)
                                        }

                                        Text(ind.formattedValue)
                                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                            .foregroundColor(theme.primaryText)
                                            .frame(width: 220, alignment: .trailing)
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .background(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .fill(isSelected ? theme.systemBlueAccent.opacity(theme.isDark ? 0.18 : 0.11) : theme.elevatedCardFill)
                                    )
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
                    }
                }
            }
        }
    }

    // MARK: - Tab 4: Top App Disk Writers & Unified RAM Swap Pressure

    private func writersAndSwapContent(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if let rt = viewModel.runtime {
                HStack(spacing: 12) {
                    horizonCard(
                        badge: "APPLE SILICON & UPTIME",
                        title: rt.formattedUptime,
                        subtitle: "\(rt.chipBrand) (\(rt.cpuCoreCount)-core) · macOS \(rt.macOSVersion.isEmpty ? "arm64" : rt.macOSVersion)",
                        accent: theme.systemBlueAccent,
                        theme: theme
                    )
                    horizonCard(
                        badge: "UNIFIED / PHYSICAL RAM",
                        title: StorageFormatter.bytes(rt.physicalRAMBytes, decimals: 0),
                        subtitle: "Swap Used: \(StorageFormatter.bytes(rt.swapUsedBytes)) of \(StorageFormatter.bytes(rt.swapTotalBytes))",
                        accent: rt.swapUsedBytes > 2_000_000_000 ? theme.amberWarn : theme.emeraldOk,
                        theme: theme
                    )
                    horizonCard(
                        badge: "ACTIVE PROCESS WRITES",
                        title: StorageFormatter.bytes(rt.sumProcessBytesWritten),
                        subtitle: "Cumulative bytes written by running user processes since launch",
                        accent: theme.brandAccent,
                        theme: theme
                    )
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("TOP RUNNING APP DISK WRITERS (ACTIVITY MONITOR DISK EQUIVALENT)")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(theme.sectionHeaderText)
                    Spacer()
                    Text("Read-only via Darwin `proc_pid_rusage`")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }

                if viewModel.topWriters.isEmpty {
                    Text("No process write counters returned for the current user session.")
                        .font(.system(size: 11.5))
                        .foregroundColor(theme.secondaryText)
                        .padding(14)
                } else {
                    VStack(spacing: 1) {
                        ForEach(viewModel.topWriters.prefix(15)) { proc in
                            HStack(spacing: 10) {
                                Text(proc.processName)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(theme.primaryText)
                                    .lineLimit(1)

                                Text("PID \(proc.pid)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(theme.secondaryText)

                                Spacer()

                                Text("\(StorageFormatter.bytes(proc.bytesRead)) read")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundColor(theme.secondaryText)
                                    .frame(width: 110, alignment: .trailing)

                                Text("\(StorageFormatter.bytes(proc.bytesWritten)) written")
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(theme.systemBlueAccent)
                                    .frame(width: 130, alignment: .trailing)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(theme.elevatedCardFill)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
                }
            }
        }
    }

    // MARK: - Tab 5: Historical Wear Trends (Swift Charts) & Curated Video Field Guide

    private func trendsAndVideoGuideContent(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let history = viewModel.historyForSelectedDrive
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("SAVED S.M.A.R.T. SNAPSHOT HISTORY (\(history.count) RECORDED)")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(theme.sectionHeaderText)
                    Spacer()
                    Button {
                        viewModel.logManualSnapshot()
                    } label: {
                        Label("Save Snapshot Now", systemImage: "plus.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(theme.systemBlueAccent)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                if #available(macOS 13.0, *), history.count >= 2 {
                    Chart(history) { item in
                        LineMark(
                            x: .value("Time", item.capturedAt),
                            y: .value("Health %", item.overallHealthRating)
                        )
                        .foregroundStyle(theme.emeraldOk)
                        PointMark(
                            x: .value("Time", item.capturedAt),
                            y: .value("Health %", item.overallHealthRating)
                        )
                        .foregroundStyle(theme.emeraldOk)
                    }
                    .chartYScale(domain: 0...100)
                    .frame(height: 150)
                } else {
                    Text("Click 'Save Snapshot Now' (⌘S) or keep PulseDisk in your Menu Bar — as daily snapshots accumulate, Swift Charts plots your SSD's real wear curve and exact per-drive GB/day trend.")
                        .font(.system(size: 11.5))
                        .foregroundColor(theme.secondaryText)
                        .padding(.vertical, 8)
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // Curated Summary of Created Tech Video + DriveDx Principles
            VStack(alignment: .leading, spacing: 10) {
                Text("CURATED FIELD GUIDE — CREATED TECH VIDEO & DRIVEDX ESSENTIALS")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.5)
                    .foregroundColor(theme.sectionHeaderText)

                guideBullet(
                    number: "1",
                    title: "Why `Percentage Used` is NOT Storage Used",
                    body: "A reading of 7% Life Used means 7% of the manufacturer's rated flash-wear budget has been used — NOT 7% of disk capacity. Even if it passes 100%, many 256 GB Mac SSDs survive 2 PB to 5 PB (2,000–5,000 TB) of writes before failing.",
                    theme: theme
                )
                guideBullet(
                    number: "2",
                    title: "Why Base 8 GB Macs Sometimes Show Higher TBW",
                    body: "Running memory-intensive apps (4K editing, many browser tabs, or Rosetta 2 apps) on smaller unified RAM spills memory into SSD swap. Don't panic-compare your TBW to someone else's — use your own GB/day trajectory.",
                    theme: theme
                )
                guideBullet(
                    number: "3",
                    title: "Pre-Fail Indicators Matter More Than Total TBW",
                    body: "Following DriveDx's early-warning methodology, sudden rises in `Media & Data Integrity Errors`, `Reallocated Sectors`, or `Available Spare` dropping toward threshold are urgent backup signals — even on a young SSD with 1% wear.",
                    theme: theme
                )
                guideBullet(
                    number: "4",
                    title: "Activity Monitor's External Drive Caveat (Fixed Here!)",
                    body: "In macOS Activity Monitor, total `Data Written` since boot combines internal AND external drives. PulseDisk tracks per-SSD S.M.A.R.T. snapshots so external video scratch disks never skew your internal SSD lifespan estimate.",
                    theme: theme
                )
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
        }
    }

    // MARK: - Small Reusable View Helpers

    private func statColumn(label: String, value: String, sub: String, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(theme.secondaryText)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(theme.primaryText)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 9.5))
                .foregroundColor(theme.secondaryText)
                .lineLimit(1)
        }
    }

    private func horizonCard(badge: String, title: String, subtitle: String, accent: Color, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(badge)
                .font(.system(size: 9.5, weight: .bold))
                .tracking(0.4)
                .foregroundColor(accent)
            Text(title)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundColor(theme.primaryText)
            Text(subtitle)
                .font(.system(size: 10.5))
                .foregroundColor(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
    }

    private func enduranceBarRow(label: String, currentBytes: UInt64, targetBytes: UInt64, color: Color, theme: StudioTheme) -> some View {
        let ratio = targetBytes > 0 ? min(1.0, Double(currentBytes) / Double(targetBytes)) : 0
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text(String(format: "%.2f%% consumed (%@ written)", ratio * 100.0, StorageFormatter.bytes(currentBytes)))
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(theme.secondaryText)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.subtleTrackFill)
                    Capsule()
                        .fill(color)
                        .frame(width: max(6, geo.size.width * CGFloat(ratio)))
                }
            }
            .frame(height: 8)
        }
    }

    private func methodRateCard(method: String, rate: String, detail: String, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(method)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(theme.secondaryText)
            Text(rate)
                .font(.system(size: 17, weight: .bold, design: .monospaced))
                .foregroundColor(theme.primaryText)
            Text(detail)
                .font(.system(size: 10))
                .foregroundColor(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
    }

    private func guideBullet(number: String, title: String, body: String, theme: StudioTheme) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 20, height: 20)
                .background(Circle().fill(theme.brandAccent))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(theme.primaryText)
                Text(body)
                    .font(.system(size: 11))
                    .foregroundColor(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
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

// MARK: - Sheet: Settings & Safety Overview (`⌘,`)

private struct PulseDiskSettingsSheet: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("PulseDisk Preferences, License & Safety")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
                Text("v1.1.0 · Free & Open Source (GPL-3.0)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(.secondary)
            }

            GroupBox("Appearance & Privacy") {
                VStack(alignment: .leading, spacing: 10) {
                    Picker("Appearance Theme:", selection: $viewModel.preferences.themeMode) {
                        ForEach(AppThemeMode.allCases) { m in
                            Text(m.menuTitle).tag(m)
                        }
                    }
                    Toggle("Hide hardware serial numbers on screen & exported cards", isOn: $viewModel.preferences.hideSerialNumbers)
                    Toggle("Show Created Tech video benchmark drives in left sidebar", isOn: $viewModel.preferences.showVideoReferenceProfiles)
                }
                .padding(6)
            }

            GroupBox("Built-In Dual Engine & Strictly Read-Only Safety") {
                Text("PulseDisk ships 100% self-contained for Apple Silicon M-series Macs (M1–M5, macOS 13.0+) with an embedded arm64 build of `smartmontools 7.5` (`smartctl` + `drivedb.h`) alongside Apple's public `IOKit` NVMe S.M.A.R.T. interface. PulseDisk NEVER writes test files, NEVER runs `-t` self-tests, and NEVER modifies disks. Licensed under GNU GPL-3.0-or-later; independent clean-room project not affiliated with Apple Inc. or BinaryFruit.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .padding(6)
            }

            HStack {
                Spacer()
                Button("Done") {
                    viewModel.isShowingSettingsSheet = false
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 520)
    }
}
