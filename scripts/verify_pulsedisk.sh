#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT_DIR="$(pwd)"

echo "=================================================================="
echo " PulseDisk v1.1.0 Verification, M1–M5 Portability & GPL Gate Suite"
echo "=================================================================="

echo "[1/6] Running PulseDiskSelfTest unit, trajectory, embedded-smartctl & safety gates..."
swift run --disable-sandbox PulseDiskSelfTest

echo "[2/6] Auditing collector sources for forbidden disk-write commands & default widget policy..."
if grep -En "diskutil[[:space:]]+(erase|partition|unmount|repair)|fsck|/sbin/newfs" Sources/PulseDiskCore/Collectors/*.swift Sources/CPulseDiskBridge/*.c; then
    echo "FAIL: Forbidden disk-mutating command string detected in collector!"
    exit 1
fi
grep -q "enableTopBarWidget: Bool = false" Sources/PulseDisk/Models/AppPreferences.swift
echo "  [PASS] Zero disk-mutating commands & Top Bar Widget verified disabled by default"

echo "[3/6] Building self-contained Release PulseDisk.app (arm64 · minos 13.0)..."
chmod +x ./scripts/build_app.sh
./scripts/build_app.sh

echo "[4/6] Verifying embedded smartctl 7.5, drivedb.h, and GPL license bundle..."
BUNDLED_SMARTCTL="${ROOT_DIR}/PulseDisk.app/Contents/Resources/bin/smartctl"
BUNDLED_DRIVEDB="${ROOT_DIR}/PulseDisk.app/Contents/Resources/share/smartmontools/drivedb.h"
test -x "${BUNDLED_SMARTCTL}"
test -s "${BUNDLED_DRIVEDB}"
test -s "${ROOT_DIR}/PulseDisk.app/Contents/Resources/Licenses/PULSEDISK-GPL-3.0.txt"
test -s "${ROOT_DIR}/PulseDisk.app/Contents/Resources/Licenses/smartmontools-7.5/COPYING"
test -s "${ROOT_DIR}/Licenses/smartmontools-7.5/smartmontools-7.5.tar.gz"
"${BUNDLED_SMARTCTL}" -B "${BUNDLED_DRIVEDB}" --version | grep -q "smartmontools release 7.5"
echo "  [PASS] Embedded smartctl 7.5 + drivedb.h + GPL notices verified inside PulseDisk.app"

echo "[5/6] Verifying Apple Silicon M1–M5 portability (arm64 + minos 13.0 + zero Homebrew dylibs)..."
APP_BIN="${ROOT_DIR}/PulseDisk.app/Contents/MacOS/PulseDisk"
lipo -archs "${APP_BIN}" | grep -q "arm64"
lipo -archs "${BUNDLED_SMARTCTL}" | grep -q "arm64"
vtool -show-build "${APP_BIN}" | grep -q "minos 13.0"
vtool -show-build "${BUNDLED_SMARTCTL}" | grep -q "minos 13.0"
if otool -L "${APP_BIN}" "${BUNDLED_SMARTCTL}" | grep -E "/opt/homebrew|/usr/local"; then
    echo "FAIL: Non-system Homebrew/usr-local dylib linked!"
    exit 1
fi
echo "  [PASS] Both PulseDisk and embedded smartctl target arm64 minos 13.0 with zero external dylibs"

echo "[6/6] Verifying distributable ZIP integrity and SHA256SUMS.txt..."
(
    cd "${ROOT_DIR}/dist"
    shasum -a 256 -c SHA256SUMS.txt
)
echo "  [PASS] SHA-256 release archive checksum verified"

echo "=================================================================="
echo " ALL 6 PULSEDISK SELF-CONTAINED & M-SERIES GATES PASSED!          "
echo "=================================================================="
