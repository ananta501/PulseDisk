import AppKit
import PulseDiskCore
import SwiftUI

struct PulseDiskSettingsAndAboutSheet: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        VStack(spacing: 0) {
            // Top Header + 4-Tab Segmented Bar
            VStack(spacing: 12) {
                HStack {
                    HStack(spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [theme.emeraldOk, theme.systemBlueAccent],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 28, height: 28)
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text("PulseDisk Studio")
                                .font(.system(size: 14, weight: .bold))
                            Text("v1.2.0 · 100% Free & Open Source (GPL-3.0) · Read-Only M-Series SSD Utility")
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
        .frame(width: 660, height: 520)
    }

    // MARK: - Tab 1: General & Mac Top Bar Shortcut Widget (Disabled by Default)

    private var generalAndTopBarTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("Mac Top Bar Shortcut & Live Widget")
                                    .font(.system(size: 13, weight: .bold))
                                Text(viewModel.preferences.enableTopBarWidget ? "ACTIVE" : "DISABLED BY DEFAULT")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundColor(viewModel.preferences.enableTopBarWidget ? theme.emeraldOk : .secondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill(
                                            (viewModel.preferences.enableTopBarWidget ? theme.emeraldOk : Color.secondary)
                                                .opacity(0.14)
                                        )
                                    )
                            }
                            Text("Adds a compact `Stats`-style stacked readout (e.g. `SSD / 93%` or `NAND / 34°C`) to your macOS top menu bar with a 1-click live telemetry popover. Disabled by default so PulseDisk never clutters your menu bar uninvited.")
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

                        // Live visual preview of the Mac Top Bar item!
                        topBarLivePreviewBadge
                    }

                    Text(
                        viewModel.preferences.enableTopBarWidget
                            ? "Window behavior while enabled: Closing the main window (`⌘W`) keeps the lightweight Top Bar Widget running quietly; `⌘Q` quits completely."
                            : "Window behavior while disabled: Zero background processes — closing PulseDisk exits cleanly with nothing left in your menu bar."
                    )
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                }
                .padding(8)
            } label: {
                Label("Mac Top Bar Widget", systemImage: "menubar.rectangle")
                    .font(.system(size: 12, weight: .semibold))
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 10) {
                    Picker("Studio Appearance:", selection: $viewModel.preferences.themeMode) {
                        ForEach(AppThemeMode.allCases) { m in
                            Text(m.menuTitle).tag(m)
                        }
                    }

                    Toggle("Redact hardware serial numbers (`••••••••XXXX`) on screen, PNG cards & reports", isOn: $viewModel.preferences.hideSerialNumbers)
                    Toggle("Show Created Tech video benchmark reference drives in left sidebar", isOn: $viewModel.preferences.showVideoReferenceProfiles)
                }
                .padding(8)
            } label: {
                Label("Appearance & Privacy", systemImage: "paintbrush.pointed.fill")
                    .font(.system(size: 12, weight: .semibold))
            }
        }
    }

    private var topBarLivePreviewBadge: some View {
        let drive = viewModel.liveHardwareDrives.first ?? viewModel.selectedDrive
        let cols = TopBarStatusRenderer.columns(
            style: viewModel.preferences.menuBarMetric,
            drive: drive,
            projection: viewModel.currentProjection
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
                    Text("Why PulseDisk Exists")
                        .font(.system(size: 12.5, weight: .bold))
                    Text("macOS Disk Utility only shows a basic 'Verified' status and hides your SSD's real flash wear %, terabytes written (TBW), spare block health, and daily GB/day pace. PulseDisk combines an embedded arm64 build of `smartmontools 7.5` (`smartctl` + `drivedb.h`) with Apple's public `IOKit` NVMe S.M.A.R.T., `sysctl`, and `libproc` APIs to give every Apple Silicon Mac user complete, plain-English SSD health and lifespan projections — 100% free forever and strictly read-only.")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
            } label: {
                Label("About PulseDisk v1.2.0", systemImage: "sparkles")
                    .font(.system(size: 12, weight: .semibold))
            }

            GroupBox {
                VStack(spacing: 8) {
                    aboutRow("Detected Processor", value: rt.map { "\($0.chipBrand) (\($0.cpuCoreCount) cores)" } ?? "Apple Silicon")
                    aboutRow(
                        "Execution Mode",
                        value: (rt?.isRosettaTranslated == true)
                            ? "Rosetta 2 Translated (Warning: Uncheck 'Open using Rosetta')"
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
                            : ((rt?.isInstalledInApplications == true) ? "/Applications (Standard Install)" : (rt?.bundlePath ?? "Development / Custom Folder"))
                    )
                }
                .padding(8)
            } label: {
                Label("This Mac & Runtime Environment Check (M1–M5 Target)", systemImage: "cpu.fill")
                    .font(.system(size: 12, weight: .semibold))
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text("• **smartmontools (`smartctl` 7.5):** Upstream S.M.A.R.T. engine by Bruce Allen, Christian Franke, and contributors (`smartmontools.org`).")
                        .font(.system(size: 11))
                    Text("• **Lifespan Trajectory Methodology:** Inspired by Created Tech's macOS SSD health & daily-write guide (`100 ÷ %Used × YearsActive` + 2 PB+ endurance horizon), upgraded with per-SSD snapshot delta tracking.")
                        .font(.system(size: 11))
                    Text("• **Multi-Tier Diagnostics:** Clean-room 4-tier early-warning health model (`OK`, `Warning`, `Pre-Fail`, `Failed`) inspired by industry storage diagnostics.")
                        .font(.system(size: 11))
                }
                .foregroundColor(.secondary)
                .padding(8)
            } label: {
                Label("Methodology & Credits", systemImage: "book.closed.fill")
                    .font(.system(size: 12, weight: .semibold))
            }
        }
    }

    // MARK: - Tab 3: First-Launch Gatekeeper & Force-Install Safety Guide

    private var forceInstallAndSafetyTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            GroupBox {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Why macOS Shows an 'Unverified Developer' Prompt on Free Open-Source Apps")
                        .font(.system(size: 12.5, weight: .bold))

                    Text("PulseDisk is 100% free community software signed locally (ad-hoc) without a paid commercial Apple Developer ID subscription. When downloading a release `.zip` from GitHub, macOS attaches a `com.apple.quarantine` flag and asks you to confirm before first launch.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Safe Recommended First-Launch Steps:")
                        .font(.system(size: 11.5, weight: .semibold))

                    Text("1. Verify the release archive checksum against `SHA256SUMS.txt` (`shasum -a 256 -c SHA256SUMS.txt`).\n2. Drag `PulseDisk.app` into `/Applications` first (avoids macOS `AppTranslocation` randomized paths).\n3. Open `PulseDisk.app` → if prompted, open **System Settings → Privacy & Security → Open Anyway**, OR clear the quarantine attribute directly:")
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
                            viewModel.presentToast("Copied quarantine-clear command to clipboard")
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
                    Text("What Happens If Force-Installed on Unsupported Macs or Enclosures?")
                        .font(.system(size: 12.5, weight: .bold))

                    Text("• **Intel Macs (`x86_64`) or Rosetta 2 Forced Mode:** PulseDisk and its embedded `smartctl 7.5` binary are compiled exclusively for native Apple Silicon M-series (`M1`–`M5`, `arm64`, `macOS 13.0+`). If force-copied onto unsupported hardware or run under Rosetta translation, PulseDisk fails closed into **100% Read-Only Safe Fallback Mode** — it never crashes, never guesses fake wear percentages, and cannot harm your drive.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("• **Blocked External USB-SATA Enclosures:** Many USB-SATA bridge chips block S.M.A.R.T. commands inside macOS's user-space USB stack. PulseDisk never installs risky kernel extensions (`kext`s) that require lowering Apple Silicon boot security — instead, it probes safe user-space `-d` translation modes and clearly labels blocked bridges without raising false failure alerts.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("• **Provable Zero-Write Hardware Guarantee:** PulseDisk contains zero disk-formatting, partition, mount/unmount, speed-test file write, or `-t` S.M.A.R.T. self-test routines. Even if force-installed or closed mid-scan, your SSD data and flash cells are never touched.")
                        .font(.system(size: 11))
                        .foregroundColor(theme.emeraldOk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
            } label: {
                Label("Force-Install & Unsupported Hardware Fail-Safe Behavior", systemImage: "shield.lefthalf.filled.badge.checkmark")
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
                    Text("PulseDisk is free software licensed under the **GNU General Public License v3.0 or later**. There are no commercial tiers, subscriptions, ads, or hidden telemetry. You are free to inspect, study, modify, and redistribute the source code under the terms of the GPL.")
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
                    Text("`PulseDisk.app` bundles an unmodified `arm64` (`minos 13.0`) build of `smartctl` and `drivedb.h` from **smartmontools 7.5** (Copyright © 2002–2025 Bruce Allen, Christian Franke, et al., `https://www.smartmontools.org/`), licensed under `GPL-2.0-or-later` (compatible with `GPL-3.0-or-later` per GPLv2 Section 3).\n\nComplete corresponding source code (`smartmontools-7.5.tar.gz`, SHA-256 `690b83ca331378da9ea0d9d61008c4b22dde391387b9bbad7f29387f2595f76e`) and upstream `COPYING` notices are included in the PulseDisk repository and inside `PulseDisk.app/Contents/Resources/Licenses/`.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack {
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
                }
                .padding(8)
            } label: {
                Label("Embedded Third-Party Attribution & GPL Section 6 Source", systemImage: "shippingbox.fill")
                    .font(.system(size: 12, weight: .semibold))
            }

            GroupBox {
                Text("PulseDisk is an independent clean-room open-source utility built using Apple's public macOS SDK headers and upstream open-source `smartmontools`. PulseDisk is not affiliated with, endorsed by, or sponsored by Apple Inc., BinaryFruit (`DriveDx`), or Created Tech.")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .padding(8)
            } label: {
                Label("Clean-Room Provenance & Non-Affiliation Disclaimer", systemImage: "building.columns.fill")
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
