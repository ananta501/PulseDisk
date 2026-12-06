import AppKit
import PulseDiskCore
import SwiftUI

/// Image 3 Sidebar + Image 2 Simplified Menu:
/// Ultra-clean 218pt rail housing Brand Logo, Drives list, 4 core views (`Health`, `Speed Test`, `Details`, `Activity`),
/// and calm bottom hardware status + Settings (`⌘,`).
struct PulseDiskLeftRail: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        ZStack {
            VisualEffectSurface(material: .sidebar, blendingMode: .behindWindow)
            theme.leftRailTint

            VStack(alignment: .leading, spacing: 0) {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        brandHeader
                        drivesSection
                        checkNavigationSection
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 14)
                    .padding(.bottom, 14)
                }

                Spacer(minLength: 0)

                Rectangle()
                    .fill(theme.hairline)
                    .frame(height: 1)

                bottomStatusAndSettingsFooter
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
            }
            .frame(width: 218)
        }
        .frame(width: 218)
        .layoutPriority(2)
        .clipped()
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(theme.hairline)
                .frame(width: 1)
        }
    }

    // MARK: - Brand Header (Image 1 & Image 3)

    private var brandHeader: some View {
        HStack(spacing: 10) {
            PulseDiskLogoMark(size: 30)

            VStack(alignment: .leading, spacing: 1) {
                Text("PulseDisk")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(theme.primaryText)
                Text("SSD health & speed")
                    .font(.system(size: 10.5))
                    .foregroundColor(theme.secondaryText)
            }

            Spacer()
        }
        .padding(.horizontal, 3)
    }

    // MARK: - Drives Section (Image 3)

    private var drivesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader("Drives")

            ForEach(viewModel.liveHardwareDrives) { drive in
                let isSel = (viewModel.selectedDrive?.diskIdentity == drive.diskIdentity)
                AppleMusicRailRow(
                    title: drive.volumeName,
                    subtitle: "\(drive.isInternal ? "Internal" : "External") · \(drive.bsdName)",
                    icon: drive.isInternal ? "internaldrive" : "externaldrive",
                    iconColor: isSel ? theme.primaryText : theme.secondaryText,
                    badgeText: "\(drive.overallHealthRating)",
                    badgeColor: theme.tierColor(drive.overallHealthTier),
                    isSelected: isSel,
                    theme: theme
                ) {
                    viewModel.selectedDriveID = drive.diskIdentity
                }
            }

            if viewModel.liveHardwareDrives.allSatisfy(\.isInternal) {
                Text("External drives appear here when plugged in.")
                    .font(.system(size: 10.5))
                    .foregroundColor(theme.secondaryText.opacity(0.75))
                    .padding(.horizontal, 6)
                    .padding(.top, 2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Simplified 4-Item Check Menu (Image 3 + Image 2 Simplicity)

    private var checkNavigationSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("Check")

            ForEach(DashboardSection.allCases) { sec in
                let isSel = (viewModel.activeSection == sec)
                AppleMusicRailRow(
                    title: sec.rawValue,
                    icon: sec.icon,
                    iconColor: isSel ? theme.signalMint : theme.secondaryText,
                    shortcut: "⌘\(sec.shortcutDigit)",
                    isSelected: isSel,
                    theme: theme
                ) {
                    viewModel.activeSection = sec
                }
            }
        }
    }

    // MARK: - Calm Footer (Image 3)

    private var bottomStatusAndSettingsFooter: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(theme.signalMint)
                    .frame(width: 6.5, height: 6.5)
                Text("\(viewModel.runtime?.chipBrand ?? "Apple Silicon") · read-only")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(theme.secondaryText)
                    .lineLimit(1)
            }
            .padding(.horizontal, 6)

            AppleMusicRailRow(
                title: "Settings",
                icon: "slider.horizontal.3",
                iconColor: theme.secondaryText,
                shortcut: "⌘,",
                theme: theme
            ) {
                viewModel.openSettings(tab: .generalAndWidget)
            }
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(theme.sectionHeaderText)
            .padding(.leading, 6)
            .padding(.bottom, 1)
    }
}
