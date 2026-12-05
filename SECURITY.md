# Security & Privacy Policy

## Local-First & Zero-Network Architecture
- **Zero Telemetry / Zero Cloud Sync:** `PulseDisk` makes **zero** network requests. All S.M.A.R.T. health readings, process disk write stats, and historical wear snapshots stay 100% local on your Mac under `~/Library/Application Support/PulseDisk/snapshots.json`.
- **Default Hardware Serial Redaction:** Device serial numbers are masked by default (`••••••••XXXX`) across the live UI, exported Markdown reports, and 2x Retina PNG Health Cards so screenshots can be shared safely in bug reports, forums, or resale listings.
- **No Root / Admin Password Storage:** `PulseDisk` operates strictly in standard unprivileged macOS user space and never prompts for, caches, or transmits administrator (`sudo`) credentials.

## Command Execution Hardening
All calls to the embedded `smartctl` binary pass through `SmartctlReadOnlyPolicy`:
1. Invokes `Process` (`posix_spawn` / `execve`) directly with an explicit `[String]` argument array — **never** `/bin/sh -c`.
2. Rejects any target that does not strictly match `^/dev/disk[0-9]+$` (blocking partitions, `/dev/rdisk*`, relative paths, and metacharacters).
3. Rejects every flag outside the read-only inspection set (`--json=c`, `-a`, `-i`, `-H`, `-A`, `-d <verified-bridge>`, `-B <verified-drivedb.h>`).

## Reporting Security Issues
If you discover a security or hardware-safety issue in `PulseDisk`, please open a private security advisory on this GitHub repository rather than posting raw device identifiers publicly.
