# PulseDisk Architecture & Safety Boundaries

## 1. Layered Modular Architecture (`SwiftPM`)
- **`CPulseDiskBridge` (`Sources/CPulseDiskBridge`)**:
  - Audited read-only C bridge querying Apple's public `<IOKit/storage/nvme/NVMeSMARTLibExternal.h>` (`IONVMeSMARTInterface`), `IOBlockStorageDriver` boot I/O counters, Darwin `sysctl` (`kern.boottime`, `hw.memsize`, `vm.swapusage`, `machdep.cpu.brand_string`, `sysctl.proc_translated`), and `libproc` (`proc_pid_rusage`).
- **`PulseDiskCore` (`Sources/PulseDiskCore`)**:
  - `SmartctlReadOnlyPolicy` & `SmartctlOutputParser`: Strictly read-only whole-disk (`/dev/diskN`) argument validator and `smartctl --json=c` + plain-text parser resolving the embedded `arm64` `smartctl 7.5` + `-B drivedb.h` first.
  - `DriveHealthEvaluator`: 4-tier diagnostic scorer (`OK`, `Warning`, `Pre-Fail`, `Failed`), APFS free-space write-amplification guard, and strict separation of **Drive Health** from **Telemetry Completeness**.
  - `LifespanProjector`: 3-method daily write pace (`Lifetime SMART Avg`, `Current Boot Session`, `Per-SSD Snapshot Delta`) and multi-horizon endurance projection (`100% Rated TBW` & `2 PB+ Extended Ceiling`).
  - `DiskSpeedBenchmarkService`: User-initiated uncached (`F_NOCACHE`) sequential Read/Write & 4K random I/O benchmark with workload readiness evaluation and guaranteed atomic temp-file cleanup.
  - `SnapshotHistoryStore`: Local-only JSON history (`~/Library/Application Support/PulseDisk/snapshots.json`) with tolerant forward/backward enum decoding.
- **`PulseDisk` (`Sources/PulseDisk`)**:
  - Native SwiftUI + AppKit **2-Pane Precision Instrument Deck** (`Auto` / `Light` / `Dark`), opt-in Mac Top Bar stacked widget with in-popover `Health | Lifespan | Speed` tabs (disabled by default), and 2x Retina serial-redacted Health Card renderer.
- **`PulseDiskSelfTest` (`Sources/PulseDiskSelfTest`)**:
  - Zero-Xcode executable test harness verifying read-only command guards, JSON/plain-text SMART fixtures, lifespan math, health scoring, benchmark target validation, and storage contracts.
