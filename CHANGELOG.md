# Changelog

All notable changes to `PulseDisk` are documented in this file following [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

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
