import PulseDiskCore
import SwiftUI

struct PulseDiskLeftRail: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Traffic-light breathing space
            Spacer().frame(height: 36)

            // Brand Header (Centered Square 3-NAND Pulse Icon + Title)
            HStack(spacing: 10) {
                PulseDiskLogoMark(size: 30)

                VStack(alignment: .leading, spacing: 1) {
                    Text("PulseDisk")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Text("v\(PulseDiskVersion.current) · SSD Utility")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(theme.secondaryText)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // DRIVES LIST
                    VStack(alignment: .leading, spacing: 6) {
                        Text("DRIVES")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.6)
                            .foregroundColor(theme.sectionHeaderText)
                            .padding(.horizontal, 14)

                        VStack(spacing: 4) {
                            ForEach(viewModel.drives) { drive in
                                let selected = viewModel.selectedDrive?.diskIdentity == drive.diskIdentity
                                let tierColor = theme.tierColor(drive.overallHealthTier)
                                AppleMusicRailRow(
                                    title: drive.volumeName,
                                    subtitle: "\(drive.isInternal ? "Internal" : "External") · \(drive.bsdName)",
                                    icon: drive.isInternal ? "internaldrive" : "externaldrive",
                                    iconColor: selected ? theme.signalMint : theme.secondaryText,
                                    badgeText: "\(drive.overallHealthRating)",
                                    badgeColor: tierColor,
                                    isSelected: selected,
                                    theme: theme
                                ) {
                                    viewModel.selectedDriveID = drive.diskIdentity
                                }
                            }
                        }
                        .padding(.horizontal, 10)

                        if viewModel.drives.count <= 1 {
                            Text("External drives appear here automatically when plugged in.")
                                .font(.system(size: 10))
                                .foregroundColor(theme.secondaryText.opacity(0.75))
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 14)
                                .padding(.top, 2)
                        }
                    }

                    // WORKSPACE MENU (4 Clear Purpose-Driven Pages)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("WORKSPACE")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.6)
                            .foregroundColor(theme.sectionHeaderText)
                            .padding(.horizontal, 14)

                        VStack(spacing: 3) {
                            ForEach(DashboardSection.allCases) { sec in
                                let active = viewModel.activeSection == sec
                                AppleMusicRailRow(
                                    title: sec.rawValue,
                                    icon: sec.icon,
                                    iconColor: active ? theme.signalMint : theme.secondaryText,
                                    badgeText: (sec == .speedTest && viewModel.isBenchmarkRunning) ? "LIVE" : nil,
                                    badgeColor: theme.signalMint,
                                    shortcut: "⌘\(sec.shortcutDigit)",
                                    isSelected: active,
                                    isSpinning: sec == .speedTest && viewModel.isBenchmarkRunning,
                                    theme: theme
                                ) {
                                    viewModel.activeSection = sec
                                }
                            }
                        }
                        .padding(.horizontal, 10)
                    }

                    // QUICK TOOLS (All Key Actions One Click Away)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("QUICK TOOLS")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.6)
                            .foregroundColor(theme.sectionHeaderText)
                            .padding(.horizontal, 14)

                        VStack(spacing: 3) {
                            AppleMusicRailRow(
                                title: "Log Wear Snapshot",
                                icon: "camera.aperture",
                                iconColor: theme.systemBlueAccent,
                                shortcut: "⌘S",
                                theme: theme
                            ) {
                                viewModel.logManualSnapshot()
                            }

                            AppleMusicRailRow(
                                title: "Decode smartctl…",
                                icon: "doc.text.magnifyingglass",
                                iconColor: theme.amberWarn,
                                shortcut: "⌘I",
                                theme: theme
                            ) {
                                viewModel.isShowingSmartctlSheet = true
                            }

                            AppleMusicRailRow(
                                title: "Copy Health Card",
                                icon: "photo.on.rectangle.angled",
                                iconColor: theme.signalMint,
                                shortcut: "⌘C",
                                theme: theme
                            ) {
                                viewModel.copyHealthCardPNGToClipboard()
                            }
                        }
                        .padding(.horizontal, 10)
                    }
                }
                .padding(.bottom, 12)
            }

            Spacer(minLength: 8)

            // Bottom Apple Silicon Status + Settings Button
            VStack(alignment: .leading, spacing: 8) {
                Rectangle()
                    .fill(theme.hairline)
                    .frame(height: 1)
                    .padding(.horizontal, 12)

                HStack(spacing: 6) {
                    Circle()
                        .fill(theme.signalMint)
                        .frame(width: 6.5, height: 6.5)
                    Text("\(viewModel.runtime?.chipBrand ?? "Apple Silicon") · read-only")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(theme.secondaryText)
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)

                AppleMusicRailRow(
                    title: "Settings & Top Bar",
                    icon: "slider.horizontal.3",
                    iconColor: theme.secondaryText,
                    shortcut: "⌘,",
                    theme: theme
                ) {
                    viewModel.openSettings(tab: .generalAndWidget)
                }
                .padding(.horizontal, 10)
            }
            .padding(.bottom, 10)
        }
        .frame(width: 224)
        .background(
            ZStack {
                VisualEffectSurface(material: .sidebar, blendingMode: .behindWindow)
                theme.leftRailTint
            }
        )
    }
}
