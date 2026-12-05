# PulseDisk v1.0.0 for macOS

A **100% free, strictly read-only**, native macOS SSD S.M.A.R.T. diagnostic studio and lifespan trajectory calculator built in **Swift + SwiftUI + AppKit + Swift Charts + Apple IOKit (`NVMeSMARTLib`) + `smartmontools` (`smartctl --json=c`)**, crafted in the **3-Zone Frosted Atelier & Liquid Glass** aesthetic of `Wnapper`.

## Release Artifacts
- **Native macOS App:** `./PulseDisk.app`
- **Distributable Release Archive:** `./dist/PulseDisk-1.0.0-macOS.zip`
- **Checksum Manifest:** `./dist/SHA256SUMS.txt`

## Key Capabilities
- **100% Free Forever & Strictly Read-Only Hardware Safety** — zero paywalls, zero watermarks, zero telemetry, zero speed-test writes, zero `-t` self-test writes, and an audited whole-disk read-only argument guard.
- **Battle-Tested Dual Collector (`smartmontools` + Apple `IOKit`)** — works out-of-the-box via Apple's native `IONVMeSMARTInterface` & `IOBlockStorageDriver`, and automatically pairs with `smartmontools` (`brew install smartmontools`) for `smartctl --json=c` dual verification and external USB-NVMe/SATA enclosure bridge probing. Also includes **`Decode smartctl…` (`⌘I`)** to paste and analyze any `smartctl -a` text or JSON output.
- **Created Tech SSD Lifespan Trajectory Calculator (`⌘2`)** — computes projected years remaining to **100% Rated Wear**, **Industry Standard TBW**, and **2 PB+ Real-World Endurance Ceilings**, comparing Lifetime SMART `GB/day`, Current Boot Session `GB/day`, and Per-SSD Snapshot Delta `GB/day` (fixing Activity Monitor's external-drive mixing). Includes What-If daily write sliders and optional Created Tech video benchmark profiles (`M1 Air 256GB @ 105 TB` & `MacBook Pro 4TB @ 4.34 TB`).
- **DriveDx-Style 4-Tier Health Scoring & Plain-English Explainer (`⌘1`, `⌘3`)** — tracks `OK (Verified)`, `Warning`, `Failing (Pre-Fail)`, and `Failed` states across `Critical Warning`, `Percentage Used`, `Available Spare`, `Media & Data Integrity Errors`, `Reallocated Sectors`, `UDMA CRC Cable Errors`, `Temperature`, and **APFS Free-Space Write-Amplification Headroom**.
- **Built-In Top App Disk Writers & Swap Pressure (`⌘4`)** — reads Darwin `libproc` (`proc_pid_rusage`) and `sysctl vm.swapusage` + `kern.boottime` to reveal which running apps are writing the most gigabytes and whether unified RAM swap is accelerating SSD wear.
- **Wnapper-Style Shareable 2x Retina Health Card & Menu Bar Utility** — drag (`Drag Card`), copy (`⌘C`), or save (`⇧⌘S`) a clean 2x PNG SSD Health Card (or Markdown report `⇧⌘C` / `⌘E`) with **hardware serial numbers redacted by default**. Closing the window (`⌘W`) keeps `PulseDisk` monitoring quietly in the macOS Menu Bar (`⌘Q` quits).

## Build, Verify & Install

```bash
# Run full unit/safety test suite + Release .app build + SHA-256 verification
./scripts/verify_pulsedisk.sh

# Optional: install smartmontools for dual-source smartctl JSON + external USB bridge support
brew install smartmontools

# Launch directly or copy into /Applications
cp -R ./PulseDisk.app /Applications/
open ./PulseDisk.app
```
