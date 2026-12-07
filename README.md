<p align="center">
  <img src="assets/pulsedisk-banner.png" alt="PulseDisk — Native macOS SSD Health, Lifespan & Speed Utility" width="100%" />
</p>

# PulseDisk

**A 100% Free, Self-Contained Native macOS SSD S.M.A.R.T. Diagnostic, Lifespan Trajectory & Disk Speed Benchmark Utility — Purpose-Built for Apple Silicon M-Series Macs (`M1` · `M2` · `M3` · `M4` · `M5`).**

[![Download Latest](https://img.shields.io/badge/Download-v1.0.1%20(.dmg)-EC5A1E?style=flat&logo=apple&logoColor=white)](https://github.com/ananta501/PulseDisk/releases/latest)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/License-GPL--3.0--or--later-2ea44f)](#license--open-source-compliance)
[![Platform: macOS 13.0+](https://img.shields.io/badge/macOS-13.0%2B%20(Liquid%20Glass%20on%20macOS%2026%2B)-EC5A1E)](#apple-silicon-m-series-compatibility)
[![Architecture: Apple Silicon arm64](https://img.shields.io/badge/Apple%20Silicon-M1%20%E2%80%93%20M5%20(arm64)-4B2446)](#apple-silicon-m-series-compatibility)
[![Price: 100% Free Forever](https://img.shields.io/badge/Price-100%25%20Free%20Forever-21C978)](#what-pulsedisk-is)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-Support%20PulseDisk-FF813F?logo=buy-me-a-coffee&logoColor=white)](https://tako.id/ananta501)

---

## What PulseDisk Is

**PulseDisk** is a local-first, native **Swift + SwiftUI + AppKit** storage health and performance utility built specifically for Apple Silicon Macs in a clean **3-Zone Frosted Atelier** interface (`Auto` / `Light` / `Dark`) with **native macOS 26+ Liquid Glass controls** and automatic macOS 13–15 fallbacks.

macOS Disk Utility only exposes a binary `SMART Status: Verified` label — hiding your SSD's actual **flash wear percentage**, **lifetime terabytes written (TBW)**, **spare NAND block reserves**, **composite temperature**, **daily write rate (`GB/day`)**, and **sustained uncached Read/Write throughput (`MB/s`)**.

PulseDisk presents all of this telemetry in plain English **out of the box with zero external installs required**, combining:
1. **Embedded `smartmontools 7.5` (`smartctl` + `drivedb.h`)** — compiled natively for `arm64` (`minos 13.0`) and bundled inside `PulseDisk.app/Contents/Resources/` for internal NVMe, Thunderbolt PCIe, and cooperative external USB-NVMe/SATA enclosures.
2. **Native Apple `IOKit` S.M.A.R.T. & Kernel Collectors** — direct user-space access to Apple's public `<IOKit/storage/nvme/NVMeSMARTLibExternal.h>` (`IONVMeSMARTInterface`), `IOBlockStorageDriver` boot I/O counters, Darwin `sysctl` (`kern.boottime`, `hw.memsize`, `vm.swapusage`), and `libproc` (`proc_pid_rusage`) per-process disk write accounting.
3. **On-Demand Uncached Read/Write Speed Benchmark** — user-initiated sequential and 4K random disk throughput benchmarking with dual sweeping speedometer dials, a 14-format **`Will It Work?`** codec matrix, a **`How Fast?`** max-FPS right panel, multi-run **Test Results Table**, thermal tracking, and guaranteed atomic temp-file cleanup.

> **100% Free Forever:** No trial limits, no Pro paywalls, no watermarks, no ads, and **zero network or telemetry calls**.

---

## Screenshots

| Health & Lifespan (`⌘1`) | Speed Test (`⌘2`) |
| :---: | :---: |
| ![PulseDisk Health & Lifespan](assets/screenshots/01-health.png) | ![PulseDisk Speed Test](assets/screenshots/02-speed-test.png) |

| S.M.A.R.T. Attributes & Trends (`⌘3`) | Activity & Top App Writers (`⌘4`) |
| :---: | :---: |
| ![PulseDisk S.M.A.R.T. & Trends](assets/screenshots/03-smart.png) | ![PulseDisk Activity & Swap](assets/screenshots/04-activity.png) |

<p align="center">
  <strong>Opt-In Mac Top Bar Widget & Live Popover (Disabled by Default)</strong><br /><br />
  <img src="assets/screenshots/05-topbar-widget.png" alt="PulseDisk Mac Top Bar Widget & Popover" width="420" />
</p>

---

## Key Capabilities & How PulseDisk Helps You

### 1. Unified Health & Lifespan Trajectory (`⌘1`)
- **4-Tier Early Warning Diagnostics:** Evaluates **`OK (Verified)`**, **`Warning`**, **`Failing (Pre-Fail)`**, and **`Failed`** states across `Critical Warning`, `Percentage Used`, `Available Spare` vs. `Threshold`, `Media & Data Integrity Errors`, `Reallocated Sectors`, `UDMA CRC Cable Errors`, and `Temperature`.
- **3 Daily Write Rate Models (`GB/day`):** Compares **Lifetime S.M.A.R.T. Avg**, **Current Boot Session Rate**, and **Per-SSD Saved Snapshot Delta** (isolating writes on your internal SSD without external scratch-drive noise).
- **Multi-Horizon Lifespan Forecast:** Projects years remaining until **100% Manufacturer Rated Wear** and **Extended Flash Endurance Ceilings (`2 PB+`)**, with collapsible inline Mac-Age and What-If daily write calibration.
- **APFS Free-Space Write-Amplification Guard:** Warns when free space drops below `15%`, helping reduce unnecessary NAND block erasures.

### 2. Uncached Disk Read & Write Speed Benchmark (`⌘2`)
- **True Hardware Speed:** Bypasses macOS unified RAM buffer cache using an isolated ordinary temporary file in `Caches` (or any external SSD folder you pick) to measure real **Sequential Write (`MB/s`)**, **Sequential Read (`MB/s`)**, and **4K Random Read/Write (`MB/s`)**.
- **`Will It Work?` Matrix & `How Fast?` Right Panel:** Instantly checks 14 video formats (`NTSC/PAL` → `12K DCI 60`) across `RAW (5:1)`, `ProRes 422 HQ`, and `H.265`, shows estimated max FPS in the right sidebar, and logs runs in the **Test Results Table**.
- **SSD-Safe by Design:** Runs **only** when you click `START`, shows transparent TBW wear cost (`< 0.001%` for 1 GB), monitors NAND temperature during the run, and automatically deletes the temp file on completion, Stop, or Quit.

### 3. Inline-Expandable S.M.A.R.T. Telemetry Table (`⌘3`)
- Categorized NVMe/SATA indicators with health proximity bars and delta tracking — click any row to expand its plain-English engineering explanation and recommended action inline.
- Includes **`Decode smartctl…` (`⌘I`)** to paste and inspect any `smartctl -a` text or `--json=c` output offline.

### 4. Top App Disk Writers, Unified RAM Swap & Snapshot History (`⌘4`)
- Queries Darwin `libproc` (`proc_pid_rusage`) and `sysctl vm.swapusage` to show which running apps are writing the most gigabytes since launch and whether unified memory swap is increasing daily SSD writes.

### 5. Opt-In Mac Top Bar Widget (*Disabled by Default*) & Redacted Reports
- **Clean Default:** On first launch, PulseDisk adds nothing to your macOS menu bar and leaves zero background footprint when closed.
- **Opt-In Stacked Top Bar Widget:** Enable anytime in **Settings (`⌘,`)** or the Right Sidebar for a crisp 2-line stacked menu-bar readout (`SSD / 100%`, `SSD / 56%`, `NAND / 35°C`, `WRITE / 18G/d`, or `Dual: SSD + Temp`) with an adaptive Dark & Light popover (`Health | Lifespan | Speed`) pinned to live internal SSD hardware telemetry.
- **Privacy-Safe Exports:** Copy a `2x` Retina PNG Health Card (`⌘C`) or export a Markdown report (`⌘E`) with zero hardware serial numbers exposed in the UI or exported cards.

---

## Apple Silicon M-Series Compatibility

Both `PulseDisk.app/Contents/MacOS/PulseDisk` and the embedded `PulseDisk.app/Contents/Resources/bin/smartctl` are compiled as native **`arm64`** Mach-O binaries targeting **`macOS 13.0+` (`minos 13.0`)** with **zero external Homebrew `.dylib` dependencies**:

| Target Dimension | Specification |
|---|---|
| **Apple Silicon Chips** | **Apple M1**, **M2**, **M3**, **M4**, and **M5** (Base / Pro / Max / Ultra) |
| **Supported Mac Models** | MacBook Air, MacBook Pro, Mac mini, iMac, Mac Studio, Mac Pro (Apple Silicon) |
| **macOS Versions** | macOS 13 Ventura · macOS 14 Sonoma · macOS 15 Sequoia · macOS 26 Tahoe · macOS 27+ |
| **External Dependencies** | **None** — 100% self-contained `.app` bundle |

---

## First-Launch Gatekeeper & Safe Installation

Because PulseDisk is **100% free community software** signed ad-hoc (without a paid Apple Developer ID subscription), macOS adds a quarantine flag to downloaded `.dmg` / `.zip` releases on first launch:

- **Option A (Recommended):** Open `PulseDisk-1.0.1-AppleSilicon-macOS.dmg` and drag **PulseDisk.app** into **Applications**.
- **Option B (Terminal / `.zip`):**

```bash
# 1. Verify archive integrity
shasum -a 256 -c SHA256SUMS.txt

# 2. Install into /Applications (avoids macOS AppTranslocation)
cp -R ./PulseDisk.app /Applications/

# 3. Clear quarantine attribute (or use System Settings → Privacy & Security → Open Anyway)
xattr -dr com.apple.quarantine /Applications/PulseDisk.app
open /Applications/PulseDisk.app
```

> **Note on External USB Drives:** macOS's built-in USB mass-storage driver blocks S.M.A.R.T. pass-through on most USB enclosures (including Realtek, JMicron, and ASMedia bridges). When S.M.A.R.T. is blocked over USB, PulseDisk displays `N/A` honestly instead of inventing a score — free space monitoring and Speed Test (on writable volumes) continue to work normally. **Thunderbolt 3/4/5 (PCIe NVMe)** enclosures expose native NVMe S.M.A.R.T. automatically on macOS.

---

## License, Embedded Components & Credits

- **License (`GPL-3.0-or-later`):** All PulseDisk source code is free and open-source software under the GNU General Public License v3.0 or later ([LICENSE](LICENSE), [COMPLIANCE_AND_SAFETY.md](COMPLIANCE_AND_SAFETY.md), [SECURITY.md](SECURITY.md)).
- **Embedded `smartmontools 7.5` (`GPL-2.0-or-later`):** PulseDisk bundles an unmodified `arm64` (`minos 13.0`) build of `smartctl` and `drivedb.h` from the [smartmontools project](https://www.smartmontools.org/) (`Copyright © 2002–2025 Bruce Allen, Christian Franke, smartmontools team`), invoked strictly in read-only mode (`--json=c -a`, never self-test `-t` or state mutation `-s`), with full license notices ([Licenses/THIRD_PARTY_NOTICES.md](Licenses/THIRD_PARTY_NOTICES.md)) and complete upstream source archive (`Licenses/smartmontools-7.5/smartmontools-7.5.tar.gz`) included per GPL Section 6.
- **macOS System Frameworks:** Uses Apple's public `IOKit` (`IONVMeSMARTInterface`, `IOMedia`, `IOBlockStorageDriver`), Darwin `sysctl`, `libproc`, `SwiftUI`, `AppKit`, and `UserNotifications` frameworks.
- **Versioning:** Semantic Versioning (`MAJOR.MINOR.PATCH`), bumped manually when cutting a release via `./scripts/bump_version.sh`.

---

## Disclaimer & Limitation of Liability

- **Provided "AS IS":** In accordance with **GNU GPL-3.0 Sections 15 & 16**, PulseDisk is distributed in the hope that it will be useful, **WITHOUT ANY WARRANTY** — without even the implied warranty of merchantability or fitness for a particular purpose. In no event shall the authors or copyright holders be liable for any claim, damages, hardware failure, or data loss arising from use of this software.
- **Always Keep Backups:** S.M.A.R.T. telemetry and lifespan projections are informational estimates based on hardware counters reported by your drive. Always maintain independent backups (such as Time Machine or an off-site clone).
- **Read-Only Monitoring vs. Optional Speed Test:** All S.M.A.R.T., health, thermal, and activity collectors are strictly read-only. The **Speed Test** tab writes a temporary benchmark file *only* when you explicitly click **START** on a writable drive and removes it automatically upon completion or stop.
- **No Affiliation:** PulseDisk is an independent open-source project and is not affiliated with, endorsed by, or sponsored by Apple Inc., smartmontools, or any storage manufacturer.

---

## Support Development

PulseDisk is **100% free and open-source forever** under `GPL-3.0-or-later` — no paywalls, no subscriptions, no ads. If PulseDisk helped you check your Mac's SSD health or test your external drives, you can optionally support its development:

[![Buy Me a Coffee on Tako](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-tako.id%2Fananta501-FF813F?style=for-the-badge&logo=buy-me-a-coffee&logoColor=white)](https://tako.id/ananta501)

---

## Build & Verify From Source

No Xcode installation is required — macOS Command Line Tools (`xcode-select --install`) are sufficient:

```bash
# Run full 7-gate unit, read-only safety, M1–M5 portability & Release .app verification suite
./scripts/verify_pulsedisk.sh

# Build drag-to-Applications .dmg installer
./scripts/build_dmg.sh
```
