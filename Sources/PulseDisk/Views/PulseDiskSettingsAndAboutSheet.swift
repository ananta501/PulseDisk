import AppKit
import PulseDiskCore
import SwiftUI

struct PulseDiskSettingsAndAboutSheet: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                HStack {
                    HStack(spacing: 10) {
                        PulseDiskLogoMark(size: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("PulseDisk")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(theme.primaryText)
                            Text("Version \(PulseDiskVersion.current) · Free & Open Source (GPL-3.0)")
                                .font(.system(size: 11.5, weight: .regular))
                                .foregroundColor(theme.secondaryText)
                        }
                    }

                    Spacer()

                    Button("Done") {
                        viewModel.isShowingSettingsSheet = false
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.signalMint)
                    .keyboardShortcut(.defaultAction)
                }

                // Full-Width Native macOS 26 Liquid Glass Pill Tab Bar (Fallback on macOS 13–15)
                LiquidGlassToolbarGroup(isDark: theme.isDark, spacing: 8) {
                    ForEach(SettingsSheetTab.allCases) { tab in
                        LiquidGlassPillButton(
                            title: tab.rawValue,
                            icon: tab.icon,
                            isPrimary: viewModel.activeSettingsTab == tab,
                            theme: theme
                        ) {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                viewModel.activeSettingsTab = tab
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 14)

            Divider().overlay(theme.hairline)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 18) {
                    switch viewModel.activeSettingsTab {
                    case .generalAndWidget:
                        generalAndTopBarTab
                    case .aboutAndMacCheck:
                        aboutAndMacCompatibilityTab
                    case .forceInstallGuide:
                        forceInstallAndSafetyTab
                    case .licenseAndOSS:
                        openSourceAndLicenseTab
                    }
                }
                .padding(20)
            }
        }
        .frame(width: 680, height: 540)
        .background(
            ZStack {
                VisualEffectSurface(material: .underWindowBackground, blendingMode: .behindWindow)
                theme.stageBase
            }
        )
    }

    // MARK: - Tab 1: General & Mac Top Bar Widget

    private var generalAndTopBarTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Mac Top Bar Widget")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.primaryText)

                VStack(spacing: 0) {
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Show in menu bar")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text("Compact 2-line SSD readout with adaptive Dark & Light popover. Disabled by default.")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        LiquidGlassToggle(isOn: $viewModel.preferences.enableTopBarWidget, theme: theme)
                    }
                    .padding(.vertical, 12)

                    Divider().overlay(theme.hairline)

                    HStack(spacing: 12) {
                        Text("Display style")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(theme.primaryText)

                        Picker("", selection: $viewModel.preferences.menuBarMetric) {
                            ForEach(MenuBarMetricStyle.allCases) { style in
                                Text(style.rawValue).tag(style)
                            }
                        }
                        .labelsHidden()
                        .disabled(!viewModel.preferences.enableTopBarWidget)

                        Spacer()

                        topBarLivePreviewBadge
                    }
                    .padding(.vertical, 12)
                }
                .padding(.horizontal, 16)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Appearance & Health Thresholds")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.primaryText)

                VStack(spacing: 0) {
                    HStack {
                        Text("Appearance")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(theme.primaryText)
                        Spacer()
                        Picker("", selection: $viewModel.preferences.themeMode) {
                            ForEach(AppThemeMode.allCases) { m in
                                Text(m.menuTitle).tag(m)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 170)
                    }
                    .padding(.vertical, 11)

                    Divider().overlay(theme.hairline)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("APFS free-space alert")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text("Warn when free headroom drops below threshold")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        Text("< \(Int(viewModel.preferences.freeSpaceWarningPercent))%")
                            .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(theme.primaryText)
                            .frame(width: 48, alignment: .trailing)
                        Slider(
                            value: Binding(
                                get: { viewModel.preferences.freeSpaceWarningPercent },
                                set: { viewModel.preferences.freeSpaceWarningPercent = ($0 / 5.0).rounded() * 5.0 }
                            ),
                            in: 5...30
                        )
                        .tint(theme.signalMint)
                        .frame(width: 140)
                    }
                    .padding(.vertical, 11)

                    Divider().overlay(theme.hairline)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Thermal warning threshold")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text("Flag drive temperature above this limit")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        Stepper(
                            "\(viewModel.preferences.tempWarningCelsius) °C",
                            value: $viewModel.preferences.tempWarningCelsius,
                            in: 50...80,
                            step: 5
                        )
                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                    }
                    .padding(.vertical, 11)

                    Divider().overlay(theme.hairline)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("macOS health & thermal alerts")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text("Notify when a drive overheats, runs low on space, or logs S.M.A.R.T. faults")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        LiquidGlassToggle(isOn: $viewModel.preferences.enableHealthNotifications, theme: theme)
                    }
                    .padding(.vertical, 11)

                    Divider().overlay(theme.hairline)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Launch at login")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text("Start PulseDisk automatically when you sign in to macOS")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        LiquidGlassToggle(
                            isOn: Binding(
                                get: { viewModel.launchAtLoginEnabled },
                                set: { viewModel.setLaunchAtLogin($0) }
                            ),
                            theme: theme
                        )
                    }
                    .padding(.vertical, 11)

                    Divider().overlay(theme.hairline)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Check for updates on launch")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text(viewModel.updateStatusMessage ?? "Opt-in check against GitHub Releases (off by default)")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        if let update = viewModel.availableUpdate {
                            Button(viewModel.isInstallingUpdate ? "Updating…" : "Update to v\(update.version)") {
                                viewModel.installAvailableUpdate()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.signalMint)
                            .controlSize(.small)
                            .disabled(viewModel.isInstallingUpdate)
                        } else {
                            Button(viewModel.isCheckingForUpdates ? "Checking…" : "Check Now") {
                                viewModel.checkForUpdates(userInitiated: true)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(viewModel.isCheckingForUpdates || viewModel.isInstallingUpdate)
                        }

                        LiquidGlassToggle(isOn: $viewModel.preferences.checkForUpdatesOnLaunch, theme: theme)
                    }
                    .padding(.vertical, 11)
                }
                .padding(.horizontal, 16)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }
        }
    }

    private var topBarLivePreviewBadge: some View {
        let drive = viewModel.primaryHardwareDrive
        let cols = TopBarStatusRenderer.columns(
            style: viewModel.preferences.menuBarMetric,
            drive: drive,
            projection: viewModel.primaryHardwareProjection
        )
        return HStack(spacing: 8) {
            if cols.isEmpty {
                Image(systemName: "internaldrive")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(theme.primaryText)
            } else {
                ForEach(Array(cols.enumerated()), id: \.offset) { _, col in
                    VStack(alignment: .leading, spacing: -1) {
                        Text(col.topLabel)
                            .font(.system(size: 7.5, weight: .semibold))
                            .foregroundColor(theme.secondaryText)
                        Text(col.bottomValue)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(theme.primaryText)
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4.5)
        .liquidGlass(isDark: theme.isDark, cornerRadius: 8)
        .opacity(viewModel.preferences.enableTopBarWidget ? 1.0 : 0.45)
    }

    // MARK: - Tab 2: About PulseDisk & Mac Compatibility

    private var aboutAndMacCompatibilityTab: some View {
        let rt = viewModel.runtime
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("About PulseDisk")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.primaryText)

                Text("PulseDisk is a native macOS SSD health and performance utility built for Apple Silicon M-series Macs (M1–M5). It reads S.M.A.R.T. flash wear, lifetime TBW, spare blocks, daily write pace, per-app disk activity, and on-demand uncached Read/Write speed benchmarks — 100% free, local-first, and self-contained.")
                    .font(.system(size: 12.5))
                    .foregroundColor(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("This Mac & Runtime Check")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.primaryText)

                VStack(spacing: 0) {
                    aboutRow("Processor", value: rt.map { "\($0.chipBrand) (\($0.cpuCoreCount) cores)" } ?? "Apple Silicon")
                    Divider().overlay(theme.hairline)
                    aboutRow(
                        "Execution mode",
                        value: (rt?.isRosettaTranslated == true)
                            ? "Rosetta 2 Translated"
                            : ((rt?.isArm64Native == true) ? "Native Apple Silicon (arm64)" : "Fallback Mode")
                    )
                    Divider().overlay(theme.hairline)
                    aboutRow("Operating system", value: rt.map { "macOS \($0.macOSVersion.isEmpty ? "13.0+" : $0.macOSVersion) · Uptime \($0.formattedUptime)" } ?? "macOS")
                    Divider().overlay(theme.hairline)
                    aboutRow("Unified memory", value: rt.map { "\(StorageFormatter.bytes($0.physicalRAMBytes, decimals: 0)) RAM · \(StorageFormatter.bytes($0.swapUsedBytes)) Swap" } ?? "N/A")
                    Divider().overlay(theme.hairline)
                    aboutRow(
                        "SMART engine",
                        value: (rt?.isEmbeddedSmartctl == true)
                            ? "Embedded smartctl 7.5 + drivedb.h + IOKit"
                            : "Apple IOKit Native"
                    )
                    Divider().overlay(theme.hairline)
                    aboutRow(
                        "App location",
                        value: (rt?.isAppTranslocated == true)
                            ? "AppTranslocation — Move to /Applications"
                            : ((rt?.isInstalledInApplications == true) ? "/Applications" : (rt?.bundlePath ?? "Custom Folder"))
                    )
                }
                .padding(.horizontal, 16)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }
        }
    }

    // MARK: - Tab 3: First-Launch Gatekeeper & Safety Guide

    private var forceInstallAndSafetyTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("macOS Gatekeeper & First Launch")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.primaryText)

                VStack(alignment: .leading, spacing: 10) {
                    Text("PulseDisk is free ad-hoc signed open-source software. Move `PulseDisk.app` into `/Applications`, then approve once in System Settings → Privacy & Security → Open Anyway, or run:")
                        .font(.system(size: 12))
                        .foregroundColor(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack {
                        Text("xattr -dr com.apple.quarantine /Applications/PulseDisk.app")
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundColor(theme.primaryText)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 7).fill(theme.subtleTrackFill))

                        Button("Copy") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString("xattr -dr com.apple.quarantine /Applications/PulseDisk.app", forType: .string)
                            viewModel.presentToast("Copied quarantine-clear command")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Hardware & Benchmark Safety Guarantees")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.primaryText)

                VStack(alignment: .leading, spacing: 0) {
                    safetyRow("Strictly Read-Only Monitoring", detail: "S.M.A.R.T. health, lifespan projections, app activity, and the Top Bar widget never write to any drive.")
                    Divider().overlay(theme.hairline)
                    safetyRow("Isolated Speed Benchmark", detail: "Runs only when you press START, uses an isolated uncached temporary file, and deletes it automatically on finish, Stop, or Quit.")
                    Divider().overlay(theme.hairline)
                    safetyRow("Safe Fallback Mode", detail: "If force-launched under Rosetta 2 or unsupported hardware, PulseDisk locks into safe read-only fallback mode.")
                }
                .padding(.horizontal, 16)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }
        }
    }

    // MARK: - Tab 4: Open Source & GPL-3.0 Compliance

    private var openSourceAndLicenseTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("PulseDisk License")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.primaryText)

                VStack(alignment: .leading, spacing: 4) {
                    Text("100% Free & Open Source (GPL-3.0-or-later)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(theme.primaryText)
                    Text("Zero paid tiers, zero subscriptions, zero ads, and zero telemetry.")
                        .font(.system(size: 12))
                        .foregroundColor(theme.secondaryText)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Embedded Third-Party Attribution")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.primaryText)

                VStack(alignment: .leading, spacing: 10) {
                    Text("PulseDisk bundles an unmodified arm64 (minos 13.0) build of smartctl and drivedb.h from smartmontools 7.5 (GPL-2.0-or-later, https://www.smartmontools.org/). Complete corresponding source code (smartmontools-7.5.tar.gz) and COPYING notices are included in the repository and inside PulseDisk.app/Contents/Resources/Licenses/.")
                        .font(.system(size: 12))
                        .foregroundColor(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    Button("Reveal Bundled Licenses in Finder") {
                        if let licURL = Bundle.main.resourceURL?.appendingPathComponent("Licenses"),
                           FileManager.default.fileExists(atPath: licURL.path) {
                            NSWorkspace.shared.open(licURL)
                        } else {
                            let repoLic = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Licenses")
                            NSWorkspace.shared.open(repoLic)
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }
        }
    }

    private func aboutRow(_ label: String, value: String) -> some View {
        HStack(alignment: .center) {
            Text(label)
                .font(.system(size: 12.5, weight: .regular))
                .foregroundColor(theme.secondaryText)
                .frame(width: 140, alignment: .leading)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundColor(theme.primaryText)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.vertical, 10)
    }

    private func safetyRow(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(theme.primaryText)
            Text(detail)
                .font(.system(size: 11.5))
                .foregroundColor(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 10)
    }
}
