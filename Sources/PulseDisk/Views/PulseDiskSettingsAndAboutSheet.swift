import AppKit
import PulseDiskCore
import SwiftUI

struct PulseDiskSettingsAndAboutSheet: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                HStack {
                    HStack(spacing: 9) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color(red: 0.06, green: 0.09, blue: 0.16), Color(red: 0.12, green: 0.17, blue: 0.24)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 30, height: 30)
                            Image(systemName: "gauge.with.needle.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [theme.emeraldOk, Color(red: 0.04, green: 0.72, blue: 0.96)],
                                        startPoint: .bottomLeading,
                                        endPoint: .topTrailing
                                    )
                                )
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text("PulseDisk")
                                .font(.system(size: 14, weight: .bold))
                            Text("v\(PulseDiskVersion.current) · 100% Free & Open Source (GPL-3.0) · Apple Silicon SSD Utility")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(.secondary)
                        }
                    }

                    Spacer()

                    Button("Done") {
                        viewModel.isShowingSettingsSheet = false
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                }

                Picker("", selection: $viewModel.activeSettingsTab) {
                    ForEach(SettingsSheetTab.allCases) { tab in
                        Label(tab.rawValue, systemImage: tab.icon).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Divider()

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 14) {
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
        .frame(width: 670, height: 530)
    }

    // MARK: - Tab 1: General, Thresholds & Mac Top Bar Shortcut Widget (Disabled by Default)

    private var generalAndTopBarTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("Mac Top Bar Shortcut & Live Popover")
                                    .font(.system(size: 13, weight: .bold))
                                Text(viewModel.preferences.enableTopBarWidget ? "ACTIVE" : "DISABLED BY DEFAULT")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundColor(viewModel.preferences.enableTopBarWidget ? theme.emeraldOk : .secondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill(
                                            (viewModel.preferences.enableTopBarWidget ? theme.emeraldOk : Color.secondary).opacity(0.14)
                                        )
                                    )
                            }
                            Text("Displays a compact 2-line stacked readout in your macOS menu bar with in-popover Health, Lifespan, and Speed tabs. Pinned to live internal SSD telemetry and disabled by default.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 12)
                        Toggle("", isOn: $viewModel.preferences.enableTopBarWidget)
                            .labelsHidden()
                            .toggleStyle(.switch)
                    }

                    Divider()

                    HStack(spacing: 14) {
                        Picker("Top Bar Display Style:", selection: $viewModel.preferences.menuBarMetric) {
                            ForEach(MenuBarMetricStyle.allCases) { style in
                                Text(style.rawValue).tag(style)
                            }
                        }
                        .disabled(!viewModel.preferences.enableTopBarWidget)

                        Spacer()

                        topBarLivePreviewBadge
                    }
                }
                .padding(8)
            } label: {
                Label("Mac Top Bar Widget", systemImage: "menubar.rectangle")
                    .font(.system(size: 12, weight: .semibold))
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 10) {
                    Picker("Appearance:", selection: $viewModel.preferences.themeMode) {
                        ForEach(AppThemeMode.allCases) { m in
                            Text(m.menuTitle).tag(m)
                        }
                    }

                    Toggle("Redact hardware serial numbers (`••••••••XXXX`) on screen, PNG cards & reports", isOn: $viewModel.preferences.hideSerialNumbers)

                    Divider()

                    HStack {
                        Text("APFS Free-Space Alert Threshold:")
                            .font(.system(size: 11.5))
                        Spacer()
                        Text("< \(Int(viewModel.preferences.freeSpaceWarningPercent))%")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                        Slider(value: $viewModel.preferences.freeSpaceWarningPercent, in: 5...30, step: 5)
                            .frame(width: 150)
                    }

                    HStack {
                        Text("Drive Thermal Warning Threshold:")
                            .font(.system(size: 11.5))
                        Spacer()
                        Stepper(
                            "\(viewModel.preferences.tempWarningCelsius) °C",
                            value: $viewModel.preferences.tempWarningCelsius,
                            in: 50...80,
                            step: 5
                        )
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                    }
                }
                .padding(8)
            } label: {
                Label("Appearance, Privacy & Health Thresholds", systemImage: "slider.horizontal.3")
                    .font(.system(size: 12, weight: .semibold))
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
            Text("Preview:")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.secondary)

            HStack(spacing: 8) {
                if cols.isEmpty {
                    Image(systemName: "internaldrive.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                } else {
                    ForEach(Array(cols.enumerated()), id: \.offset) { _, col in
                        VStack(alignment: .leading, spacing: -1) {
                            Text(col.topLabel)
                                .font(.system(size: 7.5, weight: .semibold))
                                .foregroundColor(.white.opacity(0.75))
                            Text(col.bottomValue)
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.black.opacity(0.82)))
            .opacity(viewModel.preferences.enableTopBarWidget ? 1.0 : 0.45)
        }
    }

    // MARK: - Tab 2: About PulseDisk & This Mac Compatibility Check

    private var aboutAndMacCompatibilityTab: some View {
        let rt = viewModel.runtime
        return VStack(alignment: .leading, spacing: 14) {
            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    Text("What PulseDisk Does & How It Helps You")
                        .font(.system(size: 12.5, weight: .bold))
                    Text("PulseDisk is a native macOS SSD diagnostic and performance utility engineered for Apple Silicon M-series Macs (`M1`–`M5`). It surfaces full S.M.A.R.T. flash wear, terabytes written (TBW), spare block health, daily write-pace lifespan projections, per-app disk write activity, and on-demand uncached Read/Write speed benchmarking (`F_NOCACHE`) — 100% free, local-first, and self-contained.")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
            } label: {
                Label("About PulseDisk v\(PulseDiskVersion.current)", systemImage: "info.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
            }

            GroupBox {
                VStack(spacing: 8) {
                    aboutRow("Detected Processor", value: rt.map { "\($0.chipBrand) (\($0.cpuCoreCount) cores)" } ?? "Apple Silicon")
                    aboutRow(
                        "Execution Mode",
                        value: (rt?.isRosettaTranslated == true)
                            ? "Rosetta 2 Translated (Uncheck 'Open using Rosetta' in Finder)"
                            : ((rt?.isArm64Native == true) ? "Native Apple Silicon (arm64 · Optimal)" : "Fallback Mode")
                    )
                    aboutRow("Operating System", value: rt.map { "macOS \($0.macOSVersion.isEmpty ? "13.0+" : $0.macOSVersion) · Uptime \($0.formattedUptime)" } ?? "macOS")
                    aboutRow("Unified Memory", value: rt.map { "\(StorageFormatter.bytes($0.physicalRAMBytes, decimals: 0)) RAM · \(StorageFormatter.bytes($0.swapUsedBytes)) Swap Used" } ?? "N/A")
                    aboutRow(
                        "Built-In SMART Engine",
                        value: (rt?.isEmbeddedSmartctl == true)
                            ? "Embedded smartctl 7.5 (arm64, minos 13.0) + drivedb.h + Apple IOKit"
                            : "Apple IOKit Native + Read-Only Collector"
                    )
                    aboutRow(
                        "App Bundle Location",
                        value: (rt?.isAppTranslocated == true)
                            ? "Gatekeeper Quarantine (/AppTranslocation) — Move to /Applications"
                            : ((rt?.isInstalledInApplications == true) ? "/Applications (Standard Install)" : (rt?.bundlePath ?? "Custom Folder"))
                    )
                }
                .padding(8)
            } label: {
                Label("This Mac & Runtime Environment Check (M1–M5 Target)", systemImage: "cpu.fill")
                    .font(.system(size: 12, weight: .semibold))
            }
        }
    }

    // MARK: - Tab 3: First-Launch Gatekeeper & Force-Install Safety Guide

    private var forceInstallAndSafetyTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            GroupBox {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Opening a Free Ad-Hoc Signed Open-Source App on macOS")
                        .font(.system(size: 12.5, weight: .bold))

                    Text("PulseDisk is 100% free community software signed locally without a paid Apple Developer ID subscription. Downloaded `.zip` releases carry macOS's `com.apple.quarantine` flag until approved once:")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("1. Verify the release archive checksum (`shasum -a 256 -c SHA256SUMS.txt`).\n2. Move `PulseDisk.app` into `/Applications` before opening (avoids `/AppTranslocation/`).\n3. Approve via **System Settings → Privacy & Security → Open Anyway**, or run:")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack {
                        Text("xattr -dr com.apple.quarantine /Applications/PulseDisk.app")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.12)))

                        Button("Copy Command") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString("xattr -dr com.apple.quarantine /Applications/PulseDisk.app", forType: .string)
                            viewModel.presentToast("Copied quarantine-clear command")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(8)
            } label: {
                Label("macOS Gatekeeper & Safe 'Open Anyway' Guide", systemImage: "lock.open.display")
                    .font(.system(size: 12, weight: .semibold))
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Fail-Safe Hardware & Benchmark Boundaries")
                        .font(.system(size: 12.5, weight: .bold))

                    Text("• **Passive Monitoring is 100% Read-Only:** S.M.A.R.T. health, lifespan tracking, process inspection, and the Top Bar widget never write to any drive and never invoke `-t` self-tests or volume mutations.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("• **User-Initiated Speed Benchmark Safety:** The Speed Benchmark runs ONLY when you click `START`, uses an isolated ordinary temporary file inside `Caches` (or your chosen folder) with `F_NOCACHE`, and guarantees automatic file removal on completion, Stop, or Quit.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("• **Unsupported / Force-Installed Environments:** If force-launched under Rosetta 2 or on non-Apple-Silicon hardware, PulseDisk automatically locks into safe read-only fallback mode without crashing or touching your drive.")
                        .font(.system(size: 11))
                        .foregroundColor(theme.emeraldOk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
            } label: {
                Label("Force-Install & Hardware Safety Guarantees", systemImage: "shield.lefthalf.filled.badge.checkmark")
                    .font(.system(size: 12, weight: .semibold))
            }
        }
    }

    // MARK: - Tab 4: Open Source, Embedded smartmontools & GPL-3.0 Compliance

    private var openSourceAndLicenseTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    Text("100% Free & Open-Source Software (`GPL-3.0-or-later`)")
                        .font(.system(size: 12.5, weight: .bold))
                    Text("PulseDisk is free software licensed under the **GNU General Public License v3.0 or later**. Zero paid tiers, zero subscriptions, zero ads, and zero telemetry.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
            } label: {
                Label("PulseDisk License", systemImage: "checkmark.seal.fill")
                    .font(.system(size: 12, weight: .semibold))
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Embedded Component: `smartmontools 7.5` (`GPL-2.0-or-later`)")
                        .font(.system(size: 12.5, weight: .bold))
                    Text("`PulseDisk.app` bundles an unmodified `arm64` (`minos 13.0`) build of `smartctl` and `drivedb.h` from **smartmontools 7.5** (Copyright © 2002–2025 Bruce Allen, Christian Franke, et al., `https://www.smartmontools.org/`), licensed under `GPL-2.0-or-later`.\n\nComplete corresponding source code (`smartmontools-7.5.tar.gz`, SHA-256 `690b83ca331378da9ea0d9d61008c4b22dde391387b9bbad7f29387f2595f76e`) and upstream `COPYING` notices are included in the repository and inside `PulseDisk.app/Contents/Resources/Licenses/`.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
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
                .padding(8)
            } label: {
                Label("Embedded Third-Party Attribution & GPL Section 6 Source", systemImage: "shippingbox.fill")
                    .font(.system(size: 12, weight: .semibold))
            }
        }
    }

    private func aboutRow(_ label: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(.secondary)
                .frame(width: 155, alignment: .leading)
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
