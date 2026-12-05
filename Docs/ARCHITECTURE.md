# PulseDisk Architecture & Safety Boundaries

## 1. Strictly Read-Only Hardware Contract
`PulseDisk` is an observational S.M.A.R.T. health diagnostic and SSD lifespan trajectory utility. It **never** modifies disks:
- Zero benchmark/speed-test file writes to target drives.
- Zero S.M.A.R.T. self-test write commands (`-t short` / `-t long`), zero `-s` feature toggles, and zero raw `/dev/rdisk*` writes.
- Zero `diskutil erase/repair/mount/unmount`, `fsck`, or `dd` invocations.

## 2. Layered Modular Architecture (`SwiftPM`)
- **`CPulseDiskBridge` (`Sources/CPulseDiskBridge`)**:
  - Audited C bridge reading Apple's official `<IOKit/storage/nvme/NVMeSMARTLibExternal.h>` (`IONVMeSMARTInterface->SMARTReadData` & `GetIdentifyData`), `IOBlockStorageDriver` per-drive boot I/O statistics, Darwin `sysctl` (`kern.boottime`, `hw.memsize`, `vm.swapusage`), and `libproc` (`proc_pid_rusage` `RUSAGE_INFO_V4`) for Activity-Monitor-grade per-process bytes written since boot.
- **`PulseDiskCore` (`Sources/PulseDiskCore`)**:
  - UI-independent Swift domain library:
    - `SmartctlReadOnlyPolicy` & `SmartctlOutputParser`: Provably read-only whole-disk (`/dev/diskN`) argument validator and `smartctl --json=c` + plain-text parser with cooperative USB bridge probing (`nvme`, `sat`, `sat,16`, `sntjmicron`, `sntasmedia`, `sntrealtek`).
    - `DriveHealthEvaluator`: DriveDx-inspired 4-tier diagnostic scorer (`OK`, `Warning`, `Pre-Fail`, `Failed`), 3 hero ratings (`Overall Health %`, `SSD Lifetime Left %`, `Thermal & Space %`), APFS write-amplification guard, and strict separation of **Drive Health** from **Telemetry Completeness** (so blocked USB bridges never trigger false failure alerts).
    - `LifespanProjector`: Implements the 3 Created Tech (`youtube.com/watch?v=r9MXWjpO7Ao`) trajectory models (`100 / %Used * ActiveYears`, Lifetime Average `GB/day`, Boot-Session & Per-SSD Historical Snapshot Delta `GB/day`, plus 2 PB+ real-world endurance ceiling).
    - `SnapshotHistoryStore`: Local-only JSON history (`~/Library/Application Support/PulseDisk/snapshots.json`) using frozen enum storage keys decoupled from UI copy.
- **`PulseDisk` (`Sources/PulseDisk`)**:
  - Native macOS SwiftUI + AppKit app styled in our **Wnapper 3-Zone Frosted Atelier & Specular Liquid Glass (`Auto` / `Light` / `Dark`)** aesthetic, featuring a persistent Menu Bar monitor and 2x Retina serial-redacted Health Card exporter.
- **`PulseDiskSelfTest` (`Sources/PulseDiskSelfTest`)**:
  - Zero-Xcode-required executable test harness verifying read-only command guards, JSON/plain-text SMART fixtures, Created Tech lifespan math, DriveDx 4-tier rules, and forward-compatible storage contracts.
