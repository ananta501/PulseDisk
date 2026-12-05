# Changelog

All notable changes to `PulseDisk` are documented in this file following [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

## [1.0.0] - 2026-12-06

### Added
- **Dual Read-Only S.M.A.R.T. Collector**: Native Apple `IOKit` (`IONVMeSMARTInterface` + `IOBlockStorageDriver`) paired with optional `smartmontools` (`smartctl --json=c`) whole-disk read-only runner and USB-NVMe/SATA bridge ladder.
- **Created Tech SSD Lifespan Trajectory Engine**: Interactive 3-model calculator (`SMART % Used Curve`, `Lifetime Average GB/day`, and `Boot Session / Per-SSD Snapshot Delta GB/day`) plus 2 PB+ real-world flash endurance horizon and built-in video benchmark profiles.
- **DriveDx-Inspired 4-Tier Early Warning Diagnostics**: `OK (Verified)`, `Warning`, `Failing (Pre-Fail)`, and `Failed` health evaluation, 3 circular gauges, plain-English indicator explainer, APFS free-space write-amplification guard, and USB bridge completeness separation.
- **Top Running App Disk Writers & Unified RAM Swap Correlator**: Native Darwin `libproc` (`proc_pid_rusage`) per-process bytes written leaderboard and `sysctl vm.swapusage` inspector.
- **Wnapper-Style 3-Zone Frosted Atelier UI & Menu Bar Monitor**: `Auto` / `Light` / `Dark` Liquid Glass UI, `⌘I` pasted `smartctl` report decoder, 2x Retina serial-redacted PNG Health Card drag/copy/save, Markdown report export, and live macOS Menu Bar readout.
