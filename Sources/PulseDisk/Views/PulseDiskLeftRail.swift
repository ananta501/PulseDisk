import PulseDiskCore
import SwiftUI

struct PulseDiskLeftRail: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Traffic-light breathing space
            Spacer().frame(height: 36)

            // Brand Header (Matches Image 2)
            HStack(spacing: 10) {
                PulseDiskLogoMark(size: 32)

                VStack(alignment: .leading, spacing: 1) {
                    Text("PulseDisk")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                    Text("SSD health & speed")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(theme.secondaryText)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // DRIVES
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Drives")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(theme.sectionHeaderText)
                            .padding(.horizontal, 14)

                        VStack(spacing: 4) {
                            ForEach(viewModel.drives) { drive in
                                let selected = viewModel.selectedDrive?.diskIdentity == drive.diskIdentity
                                AppleMusicRailRow(
                                    title: drive.volumeName,
                                    subtitle: "\(drive.isInternal ? "Internal" : "External") · \(drive.bsdName)",
                                    icon: drive.isInternal ? "internaldrive" : "externaldrive",
                                    iconColor: theme.signalMint,
                                    badgeText: "\(drive.overallHealthRating)",
                                    badgeColor: theme.signalMint,
                                    isSelected: selected,
                                    theme: theme
                                ) {
                                    viewModel.selectedDriveID = drive.diskIdentity
                                }
                            }
                        }
                        .padding(.horizontal, 10)
                    }

                    // PULSEDISK WORKSPACE
                    VStack(alignment: .leading, spacing: 6) {
                        Text("PulseDisk")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(theme.sectionHeaderText)
                            .padding(.horizontal, 14)

                        VStack(spacing: 3) {
                            ForEach(DashboardSection.allCases) { sec in
                                let active = viewModel.activeSection == sec
                                AppleMusicRailRow(
                                    title: sec.rawValue,
                                    icon: sec.icon,
                                    iconColor: theme.signalMint,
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
                }
                .padding(.bottom, 12)
            }

            Spacer(minLength: 8)

            // Clean Footer with Subtle Outline Gear Icon (Matches Image 3)
            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(viewModel.runtime?.chipBrand ?? "Apple Silicon") · read-only monitoring")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Version \(PulseDiskVersion.current)")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(theme.secondaryText.opacity(0.80))
                }

                Spacer(minLength: 4)

                Button {
                    viewModel.openSettings(tab: .generalAndWidget)
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13.5, weight: .regular))
                        .foregroundColor(theme.secondaryText)
                        .frame(width: 28, height: 28)
                        .background(
                            Circle()
                                .fill(theme.isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Settings & About (⌘,)")
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
        .frame(width: 216)
        .background(
            ZStack {
                VisualEffectSurface(material: .sidebar, blendingMode: .behindWindow)
                theme.leftRailTint
            }
        )
    }
}
