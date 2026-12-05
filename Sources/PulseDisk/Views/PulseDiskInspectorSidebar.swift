import AppKit
import PulseDiskCore
import SwiftUI

/// Zone 3 of the 3-Zone Frosted Atelier (Matched to Wnapper's InspectorSidebar):
/// Settled flat right sheet displaying Plain-English Indicator Context, Trajectory Calibration,
/// Early-Warning Thresholds, Privacy Redaction, and Theme / Card Export Footer.
struct PulseDiskInspectorSidebar: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        ZStack {
            VisualEffectSurface(material: .sheet, blendingMode: .behindWindow)
            theme.rightSheetTint

            VStack(spacing: 0) {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        selectedIndicatorGuideSection
                        trajectoryCalibrationSection
                        earlyWarningThresholdsSection
                        privacyAndMenuBarSection
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
                    .padding(.bottom, 14)
                }

                Rectangle()
                    .fill(theme.hairline)
                    .frame(height: 1)

                appearanceAndShareFooter
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
            }
            .frame(width: 282)
        }
        .frame(width: 282)
        .layoutPriority(2)
        .clipped()
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(theme.hairline)
                .frame(width: 1)
        }
    }

    // MARK: - 1. Plain-English Indicator Guide (DriveDx + Video Context)

    private var selectedIndicatorGuideSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("INDICATOR EXPLAINER")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.5)
                .foregroundColor(theme.sectionHeaderText)

            if let ind = viewModel.selectedIndicator {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(ind.name)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(theme.primaryText)
                            .lineLimit(1)
                        Spacer()
                        HealthStatusPill(tier: ind.status, theme: theme)
                    }

                    Text(ind.formattedValue)
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(theme.systemBlueAccent)

                    Rectangle().fill(theme.hairline).frame(height: 1)

                    Text(ind.plainExplanation)
                        .font(.system(size: 10.5))
                        .foregroundColor(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    if let videoNote = ind.videoTakeaway {
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "play.tv.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(theme.brandAccent)
                                .padding(.top, 2)
                            Text(videoNote)
                                .font(.system(size: 10))
                                .foregroundColor(theme.primaryText.opacity(0.88))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(7)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(theme.subtleTrackFill))
                    }

                    Text("Guidance: \(ind.recommendation)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(theme.emeraldOk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(theme.flatCardFill))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
            } else {
                Text("Select any S.M.A.R.T. health indicator to view plain-English DriveDx & Created Tech guidance.")
                    .font(.system(size: 10.5))
                    .foregroundColor(theme.secondaryText)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(theme.flatCardFill))
            }
        }
    }

    // MARK: - 2. Trajectory Calibration & What-If Simulator

    private var trajectoryCalibrationSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("TRAJECTORY CALIBRATION")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.5)
                    .foregroundColor(theme.sectionHeaderText)
                Spacer()
                Button("Reset") {
                    viewModel.resetTrajectoryCalibration()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(theme.brandAccent)
                .pointingHandCursor()
            }

            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Custom Mac Ownership Age")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(theme.primaryText)
                        Text(viewModel.preferences.useCustomOwnedDays ? "\(Int(viewModel.preferences.customOwnedDays)) days owned" : "Auto from SMART Power-On Hrs")
                            .font(.system(size: 9.8))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                    Toggle("", isOn: $viewModel.preferences.useCustomOwnedDays)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }

                if viewModel.preferences.useCustomOwnedDays {
                    Slider(value: $viewModel.preferences.customOwnedDays, in: 14...2555, step: 15)
                        .controlSize(.small)
                }

                Rectangle().fill(theme.hairline).frame(height: 1)

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("What-If Daily Write Rate")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(theme.primaryText)
                        Text(viewModel.preferences.useScenarioWriteOverride ? "\(Int(viewModel.preferences.scenarioWriteGBPerDay)) GB/day simulated" : "Using real measured pace")
                            .font(.system(size: 9.8))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                    Toggle("", isOn: $viewModel.preferences.useScenarioWriteOverride)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }

                if viewModel.preferences.useScenarioWriteOverride {
                    Slider(value: $viewModel.preferences.scenarioWriteGBPerDay, in: 5...500, step: 5)
                        .controlSize(.small)

                    HStack(spacing: 4) {
                        quickRatePreset("Light 15G", gb: 15)
                        quickRatePreset("Dev 50G", gb: 50)
                        quickRatePreset("4K 150G", gb: 150)
                        quickRatePreset("Heavy 287G", gb: 287)
                    }
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(theme.flatCardFill))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
        }
    }

    private func quickRatePreset(_ title: String, gb: Double) -> some View {
        let active = abs(viewModel.preferences.scenarioWriteGBPerDay - gb) < 1
        return Button {
            viewModel.preferences.useScenarioWriteOverride = true
            viewModel.preferences.scenarioWriteGBPerDay = gb
        } label: {
            Text(title)
                .font(.system(size: 9.2, weight: .semibold))
                .foregroundColor(active ? .white : theme.primaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 3.5)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(active ? theme.brandAccent : theme.subtleTrackFill)
                )
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    // MARK: - 3. Early Warning Thresholds

    private var earlyWarningThresholdsSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("EARLY WARNING THRESHOLDS")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.5)
                .foregroundColor(theme.sectionHeaderText)

            VStack(spacing: 8) {
                HStack {
                    Text("Free Space Guard")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text("< \(Int(viewModel.preferences.freeSpaceWarningPercent))%")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(theme.amberWarn)
                }
                Slider(value: $viewModel.preferences.freeSpaceWarningPercent, in: 5...30, step: 5)
                    .controlSize(.small)

                Rectangle().fill(theme.hairline).frame(height: 1)

                HStack {
                    Text("Thermal Warning")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Stepper(
                        "\(viewModel.preferences.tempWarningCelsius) °C",
                        value: $viewModel.preferences.tempWarningCelsius,
                        in: 50...80,
                        step: 5
                    )
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .controlSize(.mini)
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(theme.flatCardFill))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
        }
    }

    // MARK: - 4. Privacy & Mac Top Bar Widget Preferences

    private var privacyAndMenuBarSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("TOP BAR WIDGET & PRIVACY")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.5)
                .foregroundColor(theme.sectionHeaderText)

            VStack(spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Mac Top Bar Widget")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(theme.primaryText)
                        Text(viewModel.preferences.enableTopBarWidget ? "Active in macOS menu bar" : "Disabled by default")
                            .font(.system(size: 9.8))
                            .foregroundColor(viewModel.preferences.enableTopBarWidget ? theme.emeraldOk : theme.secondaryText)
                    }
                    Spacer()
                    Toggle("", isOn: $viewModel.preferences.enableTopBarWidget)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }

                if viewModel.preferences.enableTopBarWidget {
                    HStack {
                        Text("Widget Metric")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(theme.secondaryText)
                        Spacer()
                        Picker("", selection: $viewModel.preferences.menuBarMetric) {
                            ForEach(MenuBarMetricStyle.allCases) { style in
                                Text(style.rawValue).tag(style)
                            }
                        }
                        .labelsHidden()
                        .controlSize(.small)
                        .frame(width: 132)
                    }
                }

                Rectangle().fill(theme.hairline).frame(height: 1)

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Redact Serial Numbers")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(theme.primaryText)
                        Text("Safe for screenshots & sharing")
                            .font(.system(size: 9.8))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                    Toggle("", isOn: $viewModel.preferences.hideSerialNumbers)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }

                Rectangle().fill(theme.hairline).frame(height: 1)

                HStack {
                    Text("Video Benchmark Samples")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Toggle("", isOn: $viewModel.preferences.showVideoReferenceProfiles)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(theme.flatCardFill))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
        }
    }

    // MARK: - 5. Wnapper-Matched Appearance Switcher & Footer

    private var appearanceAndShareFooter: some View {
        VStack(spacing: 8) {
            HStack(spacing: 3) {
                ForEach(AppThemeMode.allCases) { mode in
                    let active = (viewModel.preferences.themeMode == mode)
                    Button {
                        viewModel.preferences.themeMode = mode
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: mode.icon)
                                .font(.system(size: 10, weight: .semibold))
                            Text(mode.rawValue)
                                .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                        }
                        .foregroundColor(active ? theme.primaryText : theme.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(active ? theme.activeSegmentFill : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
            .padding(2.5)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.subtleTrackFill))
        }
    }
}
