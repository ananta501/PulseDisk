# PulseDisk

**A 100% Free, Self-Contained, Strictly Read-Only Native macOS SSD S.M.A.R.T. Diagnostic & Lifespan Trajectory Studio — Purpose-Built for Apple Silicon M-Series Macs (`M1` · `M2` · `M3` · `M4` · `M5`).**

[![License: GPL-3.0-or-later](https://img.shields.io/badge/License-GPL--3.0--or--later-2ea44f)](#license--open-source-compliance)
[![Platform: macOS 13.0+](https://img.shields.io/badge/macOS-13.0%2B%20(Ventura%20%E2%86%92%2027%2B)-0A84FF)](#apple-silicon-m-series-compatibility)
[![Architecture: Apple Silicon arm64](https://img.shields.io/badge/Apple%20Silicon-M1%20%E2%80%93%20M5%20(arm64)-111111)](#apple-silicon-m-series-compatibility)
[![Safety: 100% Read-Only](https://img.shields.io/badge/Hardware%20Safety-100%25%20Read--Only-21C978)](#strictly-read-only-hardware-safety-guarantee)
[![Price: 100% Free Forever](https://img.shields.io/badge/Price-100%25%20Free%20Forever-FA2D48)](#what-pulsedisk-is)

---

## What PulseDisk Is

**PulseDisk** is a local-first, native **Swift + SwiftUI + AppKit + Swift Charts** storage health monitor and SSD lifespan trajectory calculator for macOS, crafted in our **3-Zone Frosted Atelier & Specular Liquid Glass (`Auto` / `Light` / `Dark`)** interface style.

macOS Disk Utility and System Information only display a binary `SMART Status: Verified` label — hiding your SSD's actual **flash wear percentage**, **lifetime terabytes written (TBW)**, **spare NAND block reserves**, **temperature**, and **daily write rate (`GB/day`)**.

PulseDisk surfaces all of these metrics in plain English **out of the box with zero external installs required**, combining:
1. **Embedded `smartmontools 7.5` (`smartctl` + `drivedb.h`)** — pre-compiled natively for `arm64` (`minos 13.0`) and bundled directly inside `PulseDisk.app/Contents/Resources/` for internal NVMe, Thunderbolt PCIe, and external USB-NVMe/SATA enclosure diagnostics.
2. **Native Apple `IOKit` S.M.A.R.T. & Kernel Collectors** — direct user-space access to Apple's public `<IOKit/storage/nvme/NVMeSMARTLibExternal.h>` (`IONVMeSMARTInterface`), `IOBlockStorageDriver` boot I/O counters, Darwin `sysctl` (`kern.boottime`, `hw.memsize`, `vm.swapusage`), and `libproc` (`proc_pid_rusage`) per-process disk write accounting.

> **100% Free Forever:** No trial limits, no Pro paywalls, no watermarks, no ads, and **zero network or telemetry calls**.

---

## Key Capabilities

### 1. Self-Contained Dual S.M.A.R.T. Engine (Zero Setup Required)
- **Works Immediately on Launch:** `smartctl 7.5` and `drivedb.h` are built directly inside `PulseDisk.app`. Users never need Homebrew, Terminal commands, kernel extensions (`kext`s), or `sudo` passwords.
- **Automatic External USB Bridge Ladder:** Probes `auto` → `nvme` → `sat` → `sat,16` → `sntjmicron` → `sntasmedia` → `sntrealtek` read-only modes to unlock cooperative USB-C SSD enclosures automatically.
- **Health vs. Telemetry Completeness Separation:** Never raises false "Drive Failing" alarms when an external USB-SATA bridge filters S.M.A.R.T. pass-through — clearly distinguishes hardware health from enclosure pass-through support.
- **`Decode smartctl…` Inspector (`⌘I`):** Paste any `smartctl -a` text or `--json=c` output from another Mac or Linux server to decode it offline.

### 2. Multi-Horizon SSD Lifespan Trajectory Calculator (`⌘2`)
Inspired by Created Tech's macOS SSD endurance methodology, PulseDisk calculates your drive's projected longevity across **three daily-write measurement methods** and **three endurance horizons**:
- **3 Daily Write Rate Models (`GB/day`):**
  1. **Lifetime S.M.A.R.T. Average:** `Total Data Units Written ÷ Active Ownership Days`
  2. **Current Boot Session Rate:** `Bytes Written Since Boot ÷ System Uptime` (`kern.boottime`)
  3. **Per-SSD Saved Snapshot Delta:** `Δ S.M.A.R.T. Bytes Written ÷ Δ Time` across local snapshots — **eliminating Activity Monitor's external-drive mixing caveat** so external scratch drives never skew your internal Mac SSD projection.
- **3 Lifespan Horizons:**
  - **Model A — S.M.A.R.T. Rated Wear (`100 ÷ %Used × ActiveYears`):** Projected years until the manufacturer's `100%` design wear mark.
  - **Model B — Industry Standard TBW:** Projected years against standard warranty-class TBW (`~600 TBW` per `1 TB` capacity).
  - **Model C — Real-World Flash Endurance Ceiling (`2 PB+`):** Projected years before typical NAND flash exhaustion observed in torture tests (`2,000+ TB` even on 256 GB SSDs), plus interactive **What-If `GB/day` sliders** and built-in reference benchmark profiles (`M1 Air 256GB @ 105 TB/yr` & `MacBook Pro 4TB`).

### 3. 4-Tier Early-Warning Diagnostics & Plain-English Explainer (`⌘1`, `⌘3`)
- **4-Tier Health Scoring:** Evaluates **`OK (Verified)`**, **`Warning`**, **`Failing (Pre-Fail)`**, and **`Failed`** states across `Critical Warning`, `Percentage Used`, `Available Spare` vs. `Available Spare Threshold`, `Media & Data Integrity Errors`, `Reallocated Sectors`, `UDMA CRC Cable Errors`, and `Composite Temperature`.
- **3 Circular Hero Gauges:** `Overall Health %`, `SSD Lifetime Left %` (`GOOD` / `AVERAGE` / `LOW` / `CRITICAL`), and `Thermal & Space %`.
- **APFS Free-Space Write-Amplification Guard:** Warns when free space drops below `15%`, explaining how full SSDs amplify internal NAND block erasures.

### 4. Top Running App Disk Writers & Unified Memory Swap Correlator (`⌘4`)
- **Per-Process Disk Write Leaderboard:** Queries Darwin `libproc` (`proc_pid_rusage`) to show which running apps wrote the most gigabytes since boot without opening Activity Monitor.
- **Unified RAM & Swap Pressure Card:** Reads physical unified memory (`8 GB` – `128 GB+`) and live `vm.swapusage` to show if memory swap is driving SSD writes.

### 5. Wnapper-Style 3-Zone Frosted Atelier UI, Redacted Health Cards & Opt-In Top Bar Widget
- **3-Zone Frosted Atelier (`Auto` / `Light` / `Dark`):** Frosted left navigation rail, calm unified top header with specular Liquid Glass islands, and a flat right inspector sheet.
- **Privacy-Safe Shareable Cards (`⌘C`, `⇧⌘S`, `Drag Card`):** Exports a crisp `2x` Retina PNG Health Card or Markdown report (`⇧⌘C`, `⌘E`) with **hardware serial numbers redacted by default (`••••••••XXXX`)**.
- **Opt-In `Stats`-Style Mac Top Bar Widget & Live Popover (*Disabled by Default*):**
  - Clean by default: PulseDisk **never** places an uninvited icon in your macOS menu bar on first launch, and exits with zero background processes when closed.
  - Enable anytime in **Settings (`⌘,`)** or the Right Inspector Sheet to mount a crisp 2-line stacked menu-bar readout (`SSD / 93%`, `SSD / 56%`, `NAND / 34°C`, `WRITE / 18G/d`, or `Dual: SSD + Temp`) with a 1-click dark telemetry & progress-bar popover!
- **Comprehensive 4-Tab About, Compatibility & Force-Install Guide (`⌘,`):** Includes live M-series SoC / Rosetta / AppTranslocation checks, first-launch Gatekeeper `Open Anyway` + `SHA-256` verification steps, and 1-click access to bundled `GPL-3.0` & `smartmontools` notices.

---

## First-Launch Gatekeeper & Force-Install Behavior

### Opening an Ad-Hoc Signed Free Open-Source `.app` on macOS
Because PulseDisk is **100% free community software** (not monetized to fund a commercial Apple Developer ID subscription), macOS attaches a `com.apple.quarantine` attribute to downloaded `.zip` archives and asks for confirmation on first launch:
1. **Verify integrity first:**
   ```bash
   shasum -a 256 -c SHA256SUMS.txt
   ```
2. **Move to `/Applications` before opening** (prevents macOS from sandboxing the app inside a temporary `/AppTranslocation/` path):
   ```bash
   cp -R ./PulseDisk.app /Applications/
   ```
3. **Allow launch** via **System Settings → Privacy & Security → Open Anyway**, or remove the quarantine attribute directly:
   ```bash
   xattr -dr com.apple.quarantine /Applications/PulseDisk.app
   ```

### What Happens If Force-Installed on Unsupported Environments?
- **Rosetta 2 / Non-M-Series Macs:** PulseDisk and its embedded `smartctl 7.5` binary target native **Apple Silicon M1–M5 (`arm64`, `macOS 13.0+`)**. If force-launched under Rosetta translation or copied onto unsupported hardware, PulseDisk detects `sysctl.proc_translated` / `hw.optional.arm64`, displays an explicit compatibility advisory banner, and **fails closed in 100% read-only fallback mode** without crashing or touching your drive.
- **AppTranslocation / Quarantine Detection:** Automatically notifies you in-app if launched directly from a quarantined `Downloads` or `.dmg` mount with 1-click copyable cleanup instructions.

---

## Apple Silicon M-Series Compatibility

Both `PulseDisk.app/Contents/MacOS/PulseDisk` and the embedded `PulseDisk.app/Contents/Resources/bin/smartctl` are compiled as native **`arm64`** Mach-O binaries targeting **`macOS 13.0+` (`minos 13.0`)** with **zero external Homebrew `.dylib` dependencies**:

| Target Dimension | Specification |
|---|---|
| **Apple Silicon Chips** | **Apple M1** (M1 / Pro / Max / Ultra), **M2** (M2 / Pro / Max / Ultra), **M3** (M3 / Pro / Max / Ultra), **M4** (M4 / Pro / Max / Ultra), **M5** series |
| **Supported Mac Models** | MacBook Air, MacBook Pro, Mac mini, iMac, Mac Studio, Mac Pro (Apple Silicon) |
| **macOS Versions** | macOS 13 Ventura · macOS 14 Sonoma · macOS 15 Sequoia · macOS 26 Tahoe · macOS 27+ |
| **External Dependencies** | **None** — 100% self-contained `.app` bundle |

---

## Strictly Read-Only Hardware Safety Guarantee

PulseDisk is engineered so it **cannot modify, stress, format, or corrupt any SSD**:
- **Zero disk writes to target drives:** No benchmark/speed-test temporary files are ever written to your SSD.
- **Zero S.M.A.R.T. write/test triggers:** `-t short`, `-t long`, `-X`, and `-s` flags are unconditionally rejected by [`SmartctlReadOnlyPolicy.swift`](Sources/PulseDiskCore/Collectors/SmartctlReadOnlyPolicy.swift).
- **Zero volume mutations:** No `diskutil erase/partition/mount/unmount/repair`, `fsck`, `newfs`, or `dd` calls exist anywhere in the codebase (enforced automatically in CI by [`scripts/verify_pulsedisk.sh`](scripts/verify_pulsedisk.sh)).
- **No `sudo` / root prompts:** Runs strictly in standard unprivileged macOS user space.

---

## License & Open-Source Compliance

### 1. Project License (`GPL-3.0-or-later`)
All `PulseDisk`-authored source code and documentation are **free and open-source software** licensed under the **GNU General Public License v3.0 or later (`GPL-3.0-or-later`)**. See [`LICENSE`](LICENSE) and [`COMPLIANCE_AND_SAFETY.md`](COMPLIANCE_AND_SAFETY.md).

### 2. Embedded Open-Source Component (`smartmontools 7.5`)
`PulseDisk.app` bundles an unmodified `arm64` (`minos 13.0`) build of **`smartmontools 7.5`** (`smartctl` and `drivedb.h`), copyright (C) 2002–2025 Bruce Allen, Christian Franke, et al., licensed under **`GPL-2.0-or-later`** (compatible with `GPL-3.0-or-later` per GPLv2 Section 3).
- Upstream project: https://www.smartmontools.org/ (`https://github.com/smartmontools/smartmontools`)
- Full attribution, build flags, and SHA-256 provenance: [`Licenses/THIRD_PARTY_NOTICES.md`](Licenses/THIRD_PARTY_NOTICES.md)
- Complete unmodified upstream source archive (per GPL Section 6): [`Licenses/smartmontools-7.5/smartmontools-7.5.tar.gz`](Licenses/smartmontools-7.5/smartmontools-7.5.tar.gz) and [`Licenses/smartmontools-7.5/COPYING`](Licenses/smartmontools-7.5/COPYING)

### 3. Clean-Room Provenance & Non-Affiliation Disclaimer
`PulseDisk` is an independent clean-room open-source utility built exclusively against Apple's public macOS SDK headers and upstream open-source `smartmontools`. **PulseDisk is not affiliated with, endorsed by, or derived from Apple Inc., BinaryFruit (`DriveDx`), or Created Tech.** All third-party product names and trademarks belong to their respective owners.

---

## Build, Verify & Install From Source

```bash
# 1. Run full 32-check unit, read-only safety, M-series minos-13.0 & bundle verification suite
./scripts/verify_pulsedisk.sh

# 2. Install self-contained PulseDisk.app to /Applications and launch
cp -R ./PulseDisk.app /Applications/
open /Applications/PulseDisk.app
```

## Repository Structure

```text
PulseDisk/
├── Package.swift                      # SwiftPM manifest (macOS 13.0+, arm64)
├── LICENSE                            # Official GNU GPL v3.0 text
├── COMPLIANCE_AND_SAFETY.md           # GPL Section 6, clean-room & read-only guarantees
├── SECURITY.md                        # Local-first privacy & command-hardening policy
├── CHANGELOG.md                       # Release history
├── Docs/
│   └── ARCHITECTURE.md                # Layered C-bridge, Core domain & SwiftUI design
├── Vendor/smartmontools/              # Portable arm64 (minos 13.0) smartctl 7.5 + drivedb.h
├── Licenses/
│   ├── THIRD_PARTY_NOTICES.md         # Attribution, build flags & SHA-256 hashes
│   └── smartmontools-7.5/             # Upstream COPYING, AUTHORS & complete 7.5 source tarball
├── Sources/
│   ├── CPulseDiskBridge/              # Audited read-only IOKit NVMe, sysctl & libproc C bridge
│   ├── PulseDiskCore/                 # Pure Swift health scorer, projector & JSON/text parsers
│   ├── PulseDisk/                     # 3-Zone Frosted Atelier SwiftUI app & Menu Bar monitor
│   └── PulseDiskSelfTest/             # Zero-Xcode unit, safety & storage-contract test runner
└── scripts/
    ├── build_app.sh                   # Self-contained .app bundler, icon generator & ZIP packager
    └── verify_pulsedisk.sh            # Automated multi-gate QA & Mach-O portability verifier
```
