# Legal Compliance, Clean-Room Provenance & Hardware Safety Statement

## 1. 100% Free & Open-Source Software (Zero Commercial Restrictions)
- **`PulseDisk` is 100% free forever.** There are no paid tiers, no subscriptions, no trial locks, no watermarks, no advertisements, and no telemetry or background network analytics.
- All `PulseDisk`-authored Swift, C, and shell source code is licensed under **GNU General Public License v3.0 or later (`GPL-3.0-or-later`)** ([LICENSE](LICENSE)).

## 2. Embedded `smartmontools` Compliance (GPL Section 6 Complete Source)
- `PulseDisk.app` bundles an unmodified `arm64` (`minos 13.0`) build of **`smartmontools 7.5`** (`smartctl` and `drivedb.h`), which is upstream open-source software licensed under **`GPL-2.0-or-later`**.
- To comply strictly and transparently with **Section 6 of the GNU GPL**:
  1. The complete, unmodified upstream source tarball (`smartmontools-7.5.tar.gz`, SHA-256 `690b83ca331378da9ea0d9d61008c4b22dde391387b9bbad7f29387f2595f76e`) is stored directly inside this repository at [`Licenses/smartmontools-7.5/smartmontools-7.5.tar.gz`](Licenses/smartmontools-7.5/smartmontools-7.5.tar.gz).
  2. Full upstream license notices (`COPYING`, `AUTHORS`, `README`, `NEWS`) and [`THIRD_PARTY_NOTICES.md`](Licenses/THIRD_PARTY_NOTICES.md) are embedded inside `PulseDisk.app/Contents/Resources/Licenses/` and packaged alongside every release archive.
  3. `PulseDisk` invokes `smartctl` strictly as a separate read-only child process (`--json=c -B <drivedb.h> -a /dev/diskN`) and clearly credits the `smartmontools` authors rather than claiming `smartctl` as proprietary work.

## 3. Clean-Room Engineering & Trademark Non-Affiliation
- **Zero Proprietary Reverse Engineering:** `PulseDisk` was engineered 100% from scratch in clean-room Swift and C using only Apple's publicly shipped macOS SDK headers (`<IOKit/storage/nvme/NVMeSMARTLibExternal.h>`, `<IOKit/storage/IOBlockStorageDriver.h>`, `<sys/sysctl.h>`, `<libproc.h>`) and upstream open-source `smartmontools` JSON schemas. No closed-source commercial binaries were decompiled, patched, or copied.
- **Independent Project Disclaimer:**
  - `PulseDisk` is an independent open-source project and is **not affiliated with, endorsed by, or sponsored by Apple Inc., BinaryFruit (`DriveDx`), or Created Tech**.
  - *Mac*, *macOS*, *MacBook Air*, *MacBook Pro*, *Apple Silicon*, and *Time Machine* are trademarks of Apple Inc.
  - *DriveDx* is a trademark of BinaryFruit. References to DriveDx diagnostic concepts (such as multi-tier pre-fail warnings) and Created Tech's educational SSD endurance formulas are strictly for interoperability education and attribution.

## 4. Provably Read-Only SSD Hardware Safety Boundary
`PulseDisk` is designed so it **cannot modify, wear down, or corrupt any SSD or HDD**:
- **Allowed Operations Only:**
  - Read-only `IONVMeSMARTInterface->SMARTReadData` & `GetIdentifyData` calls via Apple `IOKit`.
  - Read-only `smartctl --json=c -B <drivedb.h> -a [-d <bridge>] /dev/diskN` queries validated by `SmartctlReadOnlyPolicy` (whole-disk `/dev/disk<digits>` targets only).
  - Read-only `URLResourceValues` APFS capacity queries, `sysctl` (`kern.boottime`, `hw.memsize`, `vm.swapusage`), and `libproc` (`proc_pid_rusage`) process I/O counters.
- **Unconditionally Blocked / Absent Operations:**
  - **Zero** benchmark or speed-test file writes to user drives.
  - **Zero** S.M.A.R.T. self-test triggers (`-t short`, `-t long`, `-X`) or attribute mutations (`-s`).
  - **Zero** `diskutil erase/partition/mount/unmount/repair`, `fsck`, `newfs`, or `dd` commands.
  - **Zero** `/bin/sh` shell interpolation on device paths.

## 5. Apple Silicon M-Series Compatibility Matrix
Both `PulseDisk` (`PulseDisk.app/Contents/MacOS/PulseDisk`) and the embedded `smartctl 7.5` (`PulseDisk.app/Contents/Resources/bin/smartctl`) are compiled as native **`arm64`** Mach-O executables with **`minos 13.0`** (`macOS 13.0 Ventura` and newer) and zero external Homebrew `.dylib` dependencies:
- **Supported Chips:** Apple **M1** (M1 / Pro / Max / Ultra), **M2** (M2 / Pro / Max / Ultra), **M3** (M3 / Pro / Max / Ultra), **M4** (M4 / Pro / Max / Ultra), and **M5** series Macs.
- **Supported macOS Releases:** macOS 13 Ventura, macOS 14 Sonoma, macOS 15 Sequoia, macOS 26 Tahoe, and macOS 27+.
