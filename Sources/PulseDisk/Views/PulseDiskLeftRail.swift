import PulseDiskCore
import SwiftUI

struct PulseDiskLeftRail: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Traffic-light breathing space
            Spacer().frame(height: 36)

            // Brand Header
            HStack(spacing: 10) {
                PulseDiskLogoMark(size: 32)

                VStack(alignment: .leading, spacing: 1) {
                    Text("PulseDisk")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                    Text("SSD health & speed")
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundColor(theme.secondaryText)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // DRIVES (Auto-updates when external SSDs / USB / Thunderbolt disks connect)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Drives")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(theme.sectionHeaderText)
                            Spacer()
                            Text("\(viewModel.drives.count)")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundColor(theme.secondaryText)
                        }
                        .padding(.horizontal, 14)

                        VStack(spacing: 6) {
                            ForEach(viewModel.drives) { drive in
                                driveSidebarCard(drive: drive)
                            }
                        }
                        .padding(.horizontal, 10)
                    }

                    // PULSEDISK WORKSPACE
                    VStack(alignment: .leading, spacing: 8) {
                        Text("PulseDisk")
                            .font(.system(size: 12, weight: .semibold))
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

            // Clean Footer with Subtle Outline Gear Icon
            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(viewModel.runtime?.chipBrand ?? "Apple Silicon") · read-only")
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundColor(theme.secondaryText)
                        .lineLimit(1)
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
                        .liquidGlass(isDark: theme.isDark, cornerRadius: 999, interactive: true)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Settings & About (⌘,)")
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
        .frame(width: 222)
        .background(
            ZStack {
                VisualEffectSurface(material: .sidebar, blendingMode: .behindWindow)
                theme.leftRailTint
            }
        )
    }

    private func driveSidebarCard(drive: DriveSnapshot) -> some View {
        let selected = viewModel.selectedDrive?.diskIdentity == drive.diskIdentity
        let capStr = StorageFormatter.bytes(drive.totalCapacityBytes, decimals: 0)
        let usedFrac = drive.hasKnownFreeSpace ? max(0.02, min(1.0, (100.0 - drive.freeSpacePercent) / 100.0)) : 0.0
        let freePctInt = Int(drive.freeSpacePercent.rounded())
        let tempText = drive.temperatureCelsius.map { "\($0)°C" } ?? ""
        let metaLine = "\(capStr) · \(drive.isInternal ? "Internal" : "External") · \(drive.bsdName)"

        return Button {
            viewModel.selectedDriveID = drive.diskIdentity
            viewModel.benchmarkErrorMessage = nil
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    Image(systemName: drive.isInternal ? "internaldrive" : "externaldrive")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(selected ? .white : theme.signalMint)
                        .frame(width: 16)

                    Text(drive.volumeName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(selected ? .white : theme.primaryText)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    let isUnknownHealth = drive.overallHealthTier == .unknown
                    let pillColor = isUnknownHealth ? theme.secondaryText : theme.tierColor(drive.overallHealthTier)
                    Text(isUnknownHealth ? "N/A" : "\(drive.overallHealthRating)%")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(selected ? .white : pillColor)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill(
                                selected
                                    ? Color.white.opacity(0.24)
                                    : (isUnknownHealth
                                        ? theme.subtleTrackFill
                                        : pillColor.opacity(theme.isDark ? 0.16 : 0.12))
                            )
                        )
                }

                Text(metaLine)
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(selected ? Color.white.opacity(0.84) : theme.secondaryText)
                    .lineLimit(1)

                // Full-Width Usage Bar + Clean Dedicated Bottom Row (Zero Truncation!)
                VStack(spacing: 5) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(selected ? Color.white.opacity(0.28) : theme.subtleTrackFill)
                            Capsule()
                                .fill(selected ? Color.white : theme.signalMint)
                                .frame(width: max(4, geo.size.width * CGFloat(usedFrac)))
                        }
                    }
                    .frame(height: 4.5)

                    HStack(spacing: 6) {
                        Text(drive.hasKnownFreeSpace ? "\(freePctInt)% free" : "not mounted")
                        Spacer()
                        if !tempText.isEmpty {
                            Text(tempText)
                        }
                        if !drive.isInternal, drive.mountPath != nil {
                            Button {
                                viewModel.safelyEjectExternalDrive(drive)
                            } label: {
                                Image(systemName: "eject.fill")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(selected ? Color.white.opacity(0.92) : theme.secondaryText)
                                    .padding(3)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                            .help("Safely eject \(drive.volumeName)")
                        }
                    }
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundColor(selected ? Color.white.opacity(0.90) : theme.secondaryText)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        selected
                            ? AnyShapeStyle(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.83, green: 0.28, blue: 0.08),
                                        Color(red: 0.925, green: 0.353, blue: 0.118),
                                        Color(red: 0.97, green: 0.58, blue: 0.19)
                                    ],
                                    startPoint: .bottomLeading,
                                    endPoint: .topTrailing
                                )
                            )
                            : AnyShapeStyle(theme.isDark ? Color.white.opacity(0.05) : Color.white.opacity(0.75))
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(selected ? Color.clear : theme.flatCardBorder, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }
}
