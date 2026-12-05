# Third-Party Open-Source Notices & Embedded Components

`PulseDisk` is **100% free and open-source software** licensed under the **GNU General Public License v3.0 or later (`GPL-3.0-or-later`)** (see [../LICENSE](../LICENSE)).

To provide a completely self-contained, zero-setup experience across all Apple Silicon M-series Macs (`M1` through `M5`), `PulseDisk.app` embeds an unmodified, portable `arm64` build of **`smartmontools` (`smartctl` + `drivedb.h`)**.

---

## 1. `smartmontools` (`smartctl` & `drivedb.h`)

- **Component:** `smartmontools` (`smartctl` CLI executable and `drivedb.h` drive database)
- **Version:** `7.5` (Released `2025-04-30`, SVN rev `r5714`)
- **Upstream Project Homepage:** https://www.smartmontools.org/
- **Upstream Source Mirror:** https://github.com/smartmontools/smartmontools
- **Copyright:** Copyright (C) 2002–2025 Bruce Allen, Christian Franke, et al.
- **License:** **GNU General Public License v2.0 or later (`GPL-2.0-or-later`)**
- **License Compatibility:** Per Section 3 of `GPL-2.0-or-later` (*"either version 2 of the License, or (at your option) any later version"*), `smartmontools` is 100% compatible with distribution alongside `PulseDisk` under **`GPL-3.0-or-later`**.

### Embedded Artifacts & Build Provenance
- **Upstream Source Tarball (`SHA-256`):**
  `690b83ca331378da9ea0d9d61008c4b22dde391387b9bbad7f29387f2595f76e` (`smartmontools-7.5.tar.gz`)
- **Complete Corresponding Source Code Included in This Repository:**
  - Exact unmodified upstream source archive: [`Licenses/smartmontools-7.5/smartmontools-7.5.tar.gz`](smartmontools-7.5/smartmontools-7.5.tar.gz)
  - Upstream license & author credits: [`Licenses/smartmontools-7.5/COPYING`](smartmontools-7.5/COPYING), [`AUTHORS`](smartmontools-7.5/AUTHORS), [`README`](smartmontools-7.5/README), [`NEWS`](smartmontools-7.5/NEWS)
- **Embedded App Bundle Paths:**
  - `PulseDisk.app/Contents/Resources/bin/smartctl`
  - `PulseDisk.app/Contents/Resources/share/smartmontools/drivedb.h`
  - `PulseDisk.app/Contents/Resources/Licenses/`
- **Compilation Target & Flags (Unmodified Source):**
  ```bash
  CFLAGS="-O2 -arch arm64 -mmacosx-version-min=13.0" \
  CXXFLAGS="-O2 -arch arm64 -mmacosx-version-min=13.0" \
  LDFLAGS="-arch arm64 -mmacosx-version-min=13.0" \
  ./configure --disable-dependency-tracking --with-nvme-devicescan
  make smartctl drivedb.h
  ```
- **Dynamic Library Linkage (`otool -L`):**
  Links exclusively against standard Apple macOS system frameworks (`CoreFoundation.framework`, `IOKit.framework`, `/usr/lib/libc++.1.dylib`, `/usr/lib/libSystem.B.dylib`). Zero third-party or Homebrew dynamic libraries are required.

---

## 2. Apple Public macOS SDK Frameworks

`PulseDisk` links against standard public frameworks shipped in Apple's macOS SDK:
- `SwiftUI.framework`, `AppKit.framework`, `Charts.framework`
- `IOKit.framework` (including Apple's public `<IOKit/storage/nvme/NVMeSMARTLibExternal.h>` header published under the Apple Public Source License v2.0)
- `CoreFoundation.framework` & Darwin `libSystem` (`sysctl`, `libproc`)
