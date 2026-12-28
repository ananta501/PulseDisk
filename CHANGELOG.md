# Changelog

All notable changes to `PulseDisk` are documented in this file following [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

## [1.0.4] - 2026-12-28

### Added
- **Unified `TBW & Lifespan` Card**: Combines the TBW budget progress bar, aligned 20-year Mac replacement timeline, expected vs. drive-implied TBW, real-world flash ceiling, annual write projection (`TB/yr`), Drive Writes Per Day (`DWPD`), write intensity badge (`Light` / `Normal` / `Heavy`) with one-click Activity writers shortcut, total drive write cycles (`× capacity`), and Read/Write ratio (`R/W`) into one clean, non-redundant card.
- **Built-In Known SSD TBW Reference Catalog (`KnownSSDTBWCatalog`)**: Offline lookup of published manufacturer TBW specs for popular NVMe/SATA drives (Samsung 990/980/970/870/T7/T9, WD_BLACK SN850X/SN770/SN580, Crucial T705/T500/P5 Plus/P3 Plus/MX500, SK hynix P41/P31, Solidigm P44 Pro, Kingston KC3000/FURY Renegade, Sabrent Rocket 4 Plus, Lexar NM790, Corsair MP600 PRO), with capacity-scaled TLC class fallback for Apple Silicon SSDs.
- **Custom Rated TBW What-If Override**: Added a `Rated TBW` toggle & slider (`150–4,000 TBW`) plus a `Reset What-if Overrides` button in the right inspector.
- **Expandable Health Score Breakdown**: Clicking the `Health score` row in Overview reveals the exact factor-by-factor point breakdown (`Critical Warnings`, `Flash Wear`, `Available Spare`, `Media Errors`, `Temperature`, `Free Space`, `Drive Self-Assessment`, and `Dual-Source Verification`).
- **Self-Test Gates 15 & 16**: Added automated tests covering smooth health wear scoring, breakdown math invariance, `>100%` wear handling, dual-source cross-check (agree & mismatch), known SSD TBW catalog lookups, DWPD, R/W ratio, write intensity, custom TBW override, and Markdown report output.

### Changed & Improved
- **S.M.A.R.T. Health Scoring Accuracy**: Replaced the abrupt `79% → 80%` wear cliff with smooth gradual scoring across `50%–79%` wear (`99 → 90/100`), added explicit `>100%` wear formatting (`"X% past rated TBW"`), and clarified `"No faults · X% wear life left"` on healthy drives.
- **Active Dual-Source Cross-Verification**: `MacSystemTelemetryCollector` now actively compares Apple IOKit NVMe SMART counters against `smartctl 7.5` JSON (tolerating minor live-tick drift) and flags any discrepancy transparently instead of blindly labeling both as verified.
- **Honest Lifespan & Ceiling Estimates**: Surfaced the `"Rough estimate (<5% wear)"` badge in the Lifespan card when wear is below `5%`, scaled the real-world endurance ceiling realistically by drive capacity, and added Expected TBW & DWPD to the Top Bar Popover and Markdown Diagnostic Report.

## [1.0.3] - 2026-12-08

### Added
- **1-Click In-App Updater (SHA-256 Verified & 1-Line Reversible)**: Added a modular `AppUpdateInstallerStrategy` in `AppUpdateInstaller.swift` (`GitHubZipSelfUpdateInstaller` + reversible `ManualBrowserUpdateInstaller`) and a one-click **"Update to vX.Y.Z"** / **"Update & Relaunch"** button in Settings and the Update Banner. Downloads the GitHub Release `.zip`, verifies its `SHA-256` against `SHA256SUMS.txt` over HTTPS, unpacks via native `ditto`, atomically swaps `PulseDisk.app` with automatic rollback on failure, and relaunches cleanly (gracefully falling back to `.dmg` download if running from a read-only DMG or AppTranslocation).

## [1.0.2] - 2026-12-08

### Fixed
- **Honest External / USB Popover Telemetry**: External USB drives without S.M.A.R.T. pass-through now show empty tracks + `N/A` for Health/Life Left and a clear `"Unavailable over USB"` notice instead of fabricated `90%` / `20 GB/day` / `50+ yrs` values.
- **Dynamic Top Bar Popover Sizing**: Enabled `NSHostingController.sizingOptions = .preferredContentSize` (macOS 13+) and bumped initial popover height so switching drives or showing the Eject row never clips the footer.
- **Honest Diagnostic Report Export**: Exported Markdown reports now print `N/A` when health is unknown, `Not mounted` when free space is unknown, and a clear S.M.A.R.T.-unavailable note instead of fallback lifespan projections.
- **Safe Eject Guard During Active Speed Test**: Blocks ejecting an external drive while a benchmark is actively running and shows a clear status toast.
- **Timer & `NSWorkspace` Observer Cleanup**: Stores volume mount/unmount observer tokens and cleans up both observers and the background refresh timer in `deinit`.

### Optimized
- **45% Smaller App Bundle (`7.1 MB → 3.9 MB`) & 65% Smaller Executable (`4.9 MB → 1.7 MB`)**: Added `strip -x` to release packaging in `scripts/build_app.sh`.
- **Lightweight Benchmark Temperature Probe**: Queries IOKit NVMe SMART directly (~1–2 ms, zero subprocesses) at the end of each Speed Test cycle instead of running a full telemetry/process sweep.
- **Main-Thread UI & Redraw Responsiveness**: Memoized `currentProjection`, `primaryHardwareProjection`, and `benchmarkPreflightBlocker` so SwiftUI `body` redraws never run synchronous `statfs`/IOKit/disk checks or re-project lifespan math on every frame.
- **30 Hz Benchmark Progress Throttle**: Throttled sequential read/write progress callbacks to `33 ms` intervals, cutting `@MainActor` task churn by >90% on fast M-series SSDs.
- **In-Memory `SnapshotHistoryStore` Cache & Zero-Write Dedupe**: Eliminated duplicate JSON reads/decodes on refresh and skips rewriting `snapshots.json` when no new snapshots were appended.
- **Faster Telemetry Refreshes**: Cached Mac setup date once per launch, probed multiple drives concurrently via `DispatchQueue.concurrentPerform`, and deferred `proc_name`/`proc_pidpath` syscalls in `CPulseDiskBridge.c` to only the top 40 disk writers (~85–90% fewer kernel syscalls).

## [1.0.1] - 2026-12-07

### Added
- **S.M.A.R.T. Snapshot Trend Sparklines** (TBW & Temperature), **Opt-In macOS Health & Thermal Notifications**, **Opt-In GitHub Releases Update Checker**, **Native Launch at Login** (`SMAppService.mainApp`), **Top Bar Popover Drive Switcher & Safe External Eject**, **Drag-to-Applications DMG Builder** (`scripts/build_dmg.sh`), **Homebrew Cask Template**, and **GitHub Actions CI**.

## [1.0.0] - 2026-12-07

### Added
- First public open-source (`GPL-3.0-or-later`) release of PulseDisk for Apple Silicon (`M1`–`M5`, `arm64`, `macOS 13.0+` with native `macOS 26+` Liquid Glass).

## [1.2.17] - 2026-12-06

### Changed
- **Pixel-Identical Dock & In-App Icon with Vivid Gradation & 45° Silhouette**: Boosted the icon background gradient (`#E63D17` red-orange → `#F3681A` orange → `#FC981D` golden amber) and sharpened the 45° diagonal shadow silhouette for clear tonal separation, updated `PulseDiskLogoMark` to load the bundled `AppIcon.icns` directly so Dock and in-app icons match 100%, and regenerated `assets/pulsedisk-banner.png` & `assets/pulsedisk-icon.png`.

## [1.2.16] - 2026-12-06

### Added & Changed
- **Wide GitHub Social Banner & Updated `README.md`**: Added `assets/pulsedisk-banner.png` (`1280 × 640`, deep Plum gradient backdrop featuring the current Orange/Plum/Blush 2-stack NAND icon) and `assets/pulsedisk-icon.png` (`512 × 512`), embedded the banner at the top of `README.md`, and refreshed documentation to reflect the 3-Zone Frosted Atelier UI, native macOS 26 Liquid Glass controls, `Will It Work?` / `How Fast?` speed test panels, and live external drive detection.

## [1.2.15] - 2026-12-06

### Changed
- **Orange (`#EC5A1E`) · Plum (`#4B2446`) · Blush Icon Palette**: Recolored the 2-stack NAND pulse `AppIcon.icns` and in-app `PulseDiskLogoMark` with a warm tangerine-to-burnt-orange gradient squircle, deep Plum stacked NAND chips, Blush metallic pins & heartbeat pulse, and warm orange pin-1 dot.
- **Unclipped Sidebar Drive Card with Logo Orange Gradation**: Placed the full-width storage usage bar above a dedicated bottom row (`40% free` on the left, `35°C` on the right) to eliminate truncation and applied the logo's orange gradation to the selected Drive card.

## [1.2.14] - 2026-12-06

### Changed
- **Full-Width Native macOS 26 Liquid Glass Pill Tabs**: Replaced flat `NSSegmentedControl` pickers in Settings (full-width 4-tab bar), Speed Test (`256 MB / 1 GB / 4 GB`), and Top Bar Popover (`Health / Lifespan / Speed`) with `GlassEffectContainer` + `.buttonStyle(.glassProminent)` / `.buttonStyle(.glass)` pills.
- **Compact Liquid Glass Toggles & Clean Tick-Free Sliders**: Adjusted `LiquidGlassToggle` to `.controlSize(.small)` to match the typography hierarchy while keeping the native macOS 26 refractive lens, and removed dotted tick marks under all sliders for clean continuous Liquid Glass progress bars.

## [1.2.13] - 2026-12-06

### Changed
- **Removed `F_NOCACHE` Jargon & Idle Label**: Removed all user-facing `F_NOCACHE` references from the Speed Test view and Settings sheet, leaving the area beneath `START` clean while idle and displaying live progress only during an active benchmark.

## [1.2.12] - 2026-12-06

### Fixed & Changed
- **Unlocked Real Native macOS 26/27 Liquid Glass Rendering**: Fixed `scripts/build_app.sh` to link `PulseDisk` with `-platform_version macos 13.0 <SDK>` (`minos 13.0` + `sdk 27.2`) instead of stamping `sdk 13.0`. This lifts macOS 26/27 out of Ventura legacy compatibility mode so native `Toggle(.switch)` refractive magnifying-glass lenses, `Picker(.segmented)` sliding glass lenses, `Slider` glass thumbs, and `.buttonStyle(.glass)` / `.glassProminent` pills render natively on macOS 26+ while keeping full `minos 13.0` fallbacks on macOS 13–15.
- **Plain-English Benchmark Label**: Replaced `F_NOCACHE` under the `START` button with `Direct SSD I/O` and added a hover tooltip explaining RAM-cache bypass.

## [1.2.11] - 2026-12-06

### Changed
- **Authentic macOS 26 Tahoe Native Liquid Glass Controls (with macOS 13–15 Fallbacks)**:
  - Switched `LiquidGlassToggle` to Apple's native `.toggleStyle(.switch)` so pressing, holding, or dragging any toggle displays macOS 26's real refractive magnifying-glass lens, with standard native switch fallback on macOS 13–15.
  - Switched `LiquidGlassPillButton` and `LiquidGlassToolbarGroup` (`S.M.A.R.T.` action bar) to native `GlassEffectContainer` + `.buttonStyle(.glassProminent)` / `.buttonStyle(.glass)` on macOS 26+, with frosted capsule fallbacks on macOS 13–15.
  - Switched segmented tab bars (`Stress size`, `Settings` tabs, and `Top Bar Popover` tabs) to native `.pickerStyle(.segmented)` on macOS 26+ for authentic refractive Liquid Glass sliding lens physics, with capsule tab fallbacks on macOS 13–15.

## [1.2.10] - 2026-12-06

### Changed & Added
- **True Native macOS 26 Liquid Glass (`.glassEffect`)**: Upgraded `LiquidGlassModifier` and `LiquidGlassPillButton` to use native SwiftUI `.glassEffect(.regular.interactive(), in: ...)` on macOS 26+ while keeping crisp `NSVisualEffectView` fallbacks for macOS 13–15 (`arm64 minos 13.0`).
- **Richer Sidebar Drive Cards & Automatic External Disk Detection**: Upgraded each `Drives` card in the sidebar to display capacity, Internal/External bus type, BSD node, health badge, usage bar, free headroom %, and live temperature, and added `NSWorkspace.didMountNotification` / `didUnmountNotification` observers so external SSDs and drives appear automatically when plugged in.
- **Refined `Health score` Row & Unified Settings Typography**: Enhanced the `Health score` row with a Liquid Glass status pill + progress bar + `100/100` readout, and redesigned `Settings` (`⌘,`) to use the exact same grouped cards, Liquid Glass capsule tabs, `LiquidGlassToggle`, and typography scale as the main app.

## [1.2.9] - 2026-12-06

### Changed
- **Clean Speedometer Readouts**: Removed the grey rectangle box inside the `WRITE` and `READ` dials so the `MB/s` digital readout sits cleanly on the dial face without colliding with scale ticks, and removed the redundant top folder circle button above `START`.
- **Full-Width Liquid Glass Pill Bar (`S.M.A.R.T.`)**: Replaced the plain action buttons with a full-width Liquid Glass capsule bar (`Log Snapshot` primary Flame Orange pill + translucent glass pills for `Decode smartctl`, `Copy 2x PNG`, and `Export .md`).
- **Subtle Sidebar Settings Gear**: Replaced the full sidebar `Settings` row with a subtle outline `gearshape` icon aligned neatly with the bottom Apple Silicon / version footer.
- **Upgraded Menu Bar Inspector & Liquid Glass Controls**: Added a live menu-bar preview badge and inline display-style picker inside the Right Sidebar `Menu bar` card, and adopted custom **Liquid Glass Toggles** and **Liquid Glass Capsule Tabs** across toggles, stress sizes, and the Top Bar popover.

## [1.2.8] - 2026-12-06

### Changed
- **Clean Apple System Settings 3-Zone UI Polish**:
  - Renamed the first tab to **Health** (`⌘1`) with a centered hero emblem, grouped **Overview** list (with inline orange progress bars), grouped **Lifespan** card (`Typical Mac replacement` zone + `Rated wear-out` + `Real-world ceiling`), and grouped **Checks** list.
  - Refined the outer 3-zone shell with solid Flame Orange active sidebar rows, outline-only SF Symbols throughout the app, a collapsible Right Inspector toggle (`sidebar.right`), and clean grouped cards (`Drive`, `What-if`, `Menu bar`, and `How Fast?` on Speed Test).
  - Adapted the **WRITE** / **READ** speedometers and central **START** trigger to the clean Flame Orange Light/Dark design language and changed the custom-folder button icon from a gear to an outline **folder** icon.
  - Standardized typography scale across every view for consistent visual hierarchy with zero sudden font-size jumps.

## [1.2.7] - 2026-12-06

### Changed
- **Flame Orange 2-Stack NAND Pulse App Icon**: Redesigned `AppIcon.icns` and `PulseDiskLogoMark` with a vibrant Vermilion-Orange → Tangerine-Amber gradient squircle, 45° diagonal long shadow, **2 stacked NAND flash IC chips** with left/right metallic gull-wing leads & pin-1 orientation dot, and a compact vermilion-orange heartbeat pulse centered in the top chip.
- **Flame Orange Main App Color Palette**: Shifted PulseDisk's primary brand color, ambient Frosted Atelier vibrancy glow, active sidebar accents, sliders, timeline bars, and primary buttons to Flame Orange while preserving crisp semantic green for OK health status and checkmarks.

## [1.2.6] - 2026-12-06

### Changed
- **System-Wide Adaptive Mac Top Bar Popover (Dark & Light)**: Updated `TopBarPopoverWidgetView` and `NSPopover` appearance syncing so the Mac Top Bar dropdown adapts seamlessly to macOS Light and Dark mode (and respects PulseDisk's Auto / Light / Dark theme picker).

## [1.2.5] - 2026-12-06

### Changed & Added
- **Machined Metallic-Bezel Speedometers & `"Will It Work?"` Codec Matrix**: Upgraded the Speed Test (`⌘2`) deck with metallic-bezel **WRITE** and **READ** speedometers featuring silver scale arcs, top-right redline ticks, cyan pointer needles, recessed `MB/s` digital boxes, and a centered circular **SPEED TEST / START** button, paired with the full 14-format **`Will It Work?`** checkmark matrix (`RAW 5:1`, `ProRes 422 HQ`, `H.265`) and multi-run Test Results Table.
- **Contextual `"How Fast?"` Right Panel**: When on the Speed Test tab, the docked Right Frosted Atelier panel automatically displays **`How Fast?`** max FPS estimates (`WRITE` / `READ`) across `RAW (5:1)`, `ProRes 422 HQ`, and `H.265` (`NTSC/PAL` through `6480 12K`) alongside 4K Random & NAND thermal vitals.
- **Removed All User-Facing Serial Number UI**: Removed hardware serial number displays and serial redaction toggles across the Drive Inspector, 2x Retina Health Card PNG, and Settings sheet.

## [1.2.4] - 2026-12-06

### Changed & Added
- **3-Zone Docked Frosted Atelier Layout**: Upgraded the app window to an edge-to-edge 3-zone Frosted Atelier architecture (Docked `224pt` Left Rail · Docked Center Stage with header bar · Docked `266pt` Right Inspector Sheet) with zero floating panels or floating bottom overlays, keeping Hardware Identity, Live Vitals, Lifespan Calibration, and Top Bar Widget controls always docked and accessible.
- **Blackmagic-Style Dual Speedometers in Speed Test (`⌘2`)**: Rearranged the Speed Test deck around dual sweeping radial speedometers (`WRITE SPEED` in Signal Mint + `READ SPEED` in System Blue) with precision radial ticks, animated needles, giant digital `MB/s` + `4K` sub-readouts, and a prominent circular **START / STOP** trigger right between the dials, paired with visible configuration tools (`256 MB / 1 GB / 4 GB`, Target Volume/Folder picker, wear safety), 2×2 Workload Readiness grid, and multi-run Test Results Table.

## [1.2.3] - 2026-12-06

### Changed & Added
- **Centered Square 3-Stack NAND Pulse App Icon**: Redesigned `AppIcon.icns` and `PulseDiskLogoMark` with a vibrant emerald-teal to mint square macOS squircle, crisp 45° diagonal shadow depth, three perfectly centered square stacked NAND chips, and a smaller, balanced heartbeat pulse centered inside the top chip.
- **Concept 1 — Apple Music Left Split + Global Liquid Glass UI**:
  - Enabled true behind-window macOS vibrancy (`underWindowBackground` + specular Liquid Glass rims) across the entire app window, floating `228pt` left sidebar, floating top header bar, floating bottom status dock, Settings sheet, and Mac Top Bar popover.
  - Added **Quick Tools** (`Log Wear Snapshot`, `Decode smartctl…`, `Copy Health Card`) directly in the floating sidebar for one-click access.
  - **Speed Test (`⌘2`) Overhaul**: Added a high-contrast, glowing **Stand-Out `START SPEED TEST` / `STOP TEST` Button** alongside a visible benchmark configuration panel (Stress Size `256 MB / 1 GB / 4 GB`, Target Volume/Folder picker with Reset, transparent TBW Wear & Auto-Cleanup summary), horizontal throughput bars, 2×2 pro workload readiness grid, and multi-run **Test Results Table**.
  - **Summary & Easy-to-Scan Lists (`⌘1`, `⌘3`, `⌘4`)**: Reorganized all functionality into clean Summary cards + scannable lists across `Summary`, `Speed Test`, `S.M.A.R.T.`, and `Activity`.

## [1.2.2] - 2026-12-06

### Changed & Added
- **Signal Mint Stacked-NAND Pulse App Icon**: Replaced the tachometer app icon with a matte obsidian squircle depicting a 3-layer stack of NAND flash chips crossed by a glowing Signal Mint (`#5CE6A0`) heartbeat pulse line whose peak breaks above the top chip edge so it reads cleanly from `1024 px` down to `16 px` Dock and menu-bar sizes.
- **Obsidian & Signal Mint UI Redesign**:
  - **Simplified Sidebar (`Drives` + `Check`)**: Clean `218pt` sidebar listing connected drives with live health pills, a simplified 4-item navigation menu (`Health ⌘1`, `Speed Test ⌘2`, `Details ⌘3`, `Activity ⌘4`), and bottom chip/read-only badge + `Settings ⌘,`.
  - **Health Overview (`⌘1`)**: Hero card with giant `100` score and live ECG heartbeat waveform, 4-column metric strip (`Wear used`, `Data written`, `Temperature`, `Free space`), `How long it will last` 0–20 year timeline with hatched `Typical Mac replacement` zone and expandable calibration controls, and `Checks` (`5 of 5 passed`) checklist.
  - **Speed Test & Test Results Table (`⌘2`)**: Horizontal throughput bars (`Write`, `Read`, `4K write`, `4K read`), 2×2 workload readiness grid (`ProRes 4K60`, `8K RAW`, `Xcode & Docker`, `Local 70B AI`), plus a full **Test Results Table** recording timestamp, target drive, test size, Seq Write, Seq Read, 4K Write, 4K Read, and NAND temperature delta across runs.
  - **Top Header `Export ▾` Menu**: Consolidated `Log Snapshot`, `Export 2x Health Card (PNG)`, `Export Markdown Report`, and `Decode smartctl…` into one clean header menu while keeping all features preserved across `Details` and `Activity`.

## [1.2.1] - 2026-12-06

### Changed & Added
- **2-Pane Precision Instrument Deck Redesign**: Replaced the legacy 3-column layout with a clean, purpose-built macOS SSD utility layout (230pt hardware & workspace sidebar + full-width single-focus instrument deck + inline-expandable S.M.A.R.T. explanations).
- **Blackmagic-Style Disk Read & Write Speed Benchmark (`⌘2`)**: Added user-initiated uncached (`F_NOCACHE`) Sequential Read/Write and 4K Random I/O benchmarking with dual sweeping speedometer arcs, selectable stress sizes (`256 MB` / `1 GB` / `4 GB`), transparent TBW wear impact preview, workload readiness checks, live thermal tracking, and guaranteed atomic temp-file cleanup.
- **Fixed Mac Top Bar Popover & Tab Decoupling**: Switched the Top Bar popover to in-place `Health | Lifespan | Speed` tabs (preventing unexpected dismissal), dispatched window opening cleanly after popover dismissal, and pinned the top-bar status readout strictly to live primary internal SSD hardware.
- **New Anodized Tachometer macOS App Icon**: Replaced the app icon with a space-black Apple Silicon tachometer squircle featuring an emerald-to-cyan speed arc and `NVMe` badge.
- **100% First-Party Professional Copy**: Removed all external video/YouTube and third-party brand references across code, UI, and documentation.
- **Automated `50 / 100` Rollover Versioning**: Added `VERSION` and `scripts/bump_version.sh` (`PATCH 0..50` → `MINOR 0..100` → `MAJOR +1`).

## [1.2.0] - 2026-12-06

### Added
- **Opt-In `Stats`-Style Mac Top Bar Widget & Live Popover (*Disabled by Default*)**: Added crisp 2-line stacked menu-bar readouts (`SSD / %`, `LIFE / %`, `NAND / °C`, `WRITE / G/d`, and `Dual: SSD + Temp`) paired with a dark interactive progress-bar & telemetry popover. Disabled by default so PulseDisk leaves zero menu-bar or background footprint unless explicitly enabled in Settings (`⌘,`) or the Right Sheet.
- **4-Tab About, M-Series Compatibility & Force-Install Guide (`⌘,`)**: Added rich tabs covering General & Top Bar Widget preview, This Mac runtime compatibility (`Apple M1–M5`, RAM/Swap, embedded engine status), macOS Gatekeeper `Open Anyway` / `xattr` & `SHA-256` verification instructions, Rosetta 2 / `AppTranslocation` fail-safe detection banners, and bundled `GPL-3.0` / `smartmontools` license inspection.

## [1.1.0] - 2026-12-06

### Added
- **100% Built-In `smartmontools 7.5` Engine**: Compiled `smartctl 7.5` (`760 KB`) and `drivedb.h` (`255 KB`) from verified upstream source with `-arch arm64 -mmacosx-version-min=13.0` (`minos 13.0`, zero Homebrew dylib dependencies) and embedded both inside `PulseDisk.app/Contents/Resources/`, eliminating any user Homebrew or Terminal install step.
- **Full Apple Silicon M-Series (`M1`–`M5`) SoC Detection & Targeting**: Added `machdep.cpu.brand_string`, CPU core count, and macOS version telemetry to `CPulseDiskBridge`, enforcing `arm64-apple-macosx13.0` across all Mach-O slices so every M1, M2, M3, M4, and M5 Mac runs `PulseDisk.app` natively.
- **Complete GNU GPL-3.0-or-later & Section 6 Source Compliance**: Upgraded repository license to verbatim FSF `GPL-3.0-or-later`, added `COMPLIANCE_AND_SAFETY.md`, `SECURITY.md`, `Licenses/THIRD_PARTY_NOTICES.md`, and bundled upstream `smartmontools-7.5` notices + complete `smartmontools-7.5.tar.gz` source archive.

## [1.0.0] - 2026-12-06

### Added
- Initial release of `PulseDisk` featuring read-only Apple `IOKit` + `smartctl --json=c` S.M.A.R.T. diagnostics, Created Tech 3-model SSD lifespan trajectory calculator, DriveDx-inspired 4-tier health gauges, `libproc` per-app disk write leaderboard, Wnapper-styled 3-Zone Frosted Atelier UI, 2x Retina redacted Health Card export, and persistent Menu Bar monitor.
