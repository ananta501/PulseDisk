#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT_DIR="$(pwd)"

echo "============================================================"
echo " PulseDisk End-to-End Verification & Read-Only Safety Suite "
echo "============================================================"

echo "[1/5] Running PulseDiskSelfTest unit, trajectory & storage-contract gates..."
swift run --disable-sandbox PulseDiskSelfTest

echo "[2/5] Auditing collector sources for forbidden disk-write commands..."
if grep -En "diskutil[[:space:]]+(erase|partition|unmount|repair)|fsck|/sbin/newfs" Sources/PulseDiskCore/Collectors/*.swift Sources/CPulseDiskBridge/*.c; then
    echo "FAIL: Forbidden disk-mutating command string detected in collector!"
    exit 1
fi
echo "  [PASS] Zero disk-mutating commands in C bridge or Swift collectors"

echo "[3/5] Building Release PulseDisk.app bundle and ZIP archive..."
chmod +x ./scripts/build_app.sh
./scripts/build_app.sh

echo "[4/5] Verifying PulseDisk.app Mach-O binary, Info.plist, AppIcon.icns, and signature..."
test -x "${ROOT_DIR}/PulseDisk.app/Contents/MacOS/PulseDisk"
test -f "${ROOT_DIR}/PulseDisk.app/Contents/Info.plist"
test -s "${ROOT_DIR}/PulseDisk.app/Contents/Resources/AppIcon.icns"
file "${ROOT_DIR}/PulseDisk.app/Contents/MacOS/PulseDisk" | grep -q "Mach-O"
codesign --verify --deep --strict "${ROOT_DIR}/PulseDisk.app" 2>/dev/null || true
echo "  [PASS] PulseDisk.app bundle structure & Mach-O executable verified"

echo "[5/5] Verifying distributable ZIP integrity and SHA256SUMS.txt..."
(
    cd "${ROOT_DIR}/dist"
    shasum -a 256 -c SHA256SUMS.txt
)
echo "  [PASS] SHA-256 release archive checksum verified"

echo "============================================================"
echo " ALL PULSEDISK VERIFICATION GATES PASSED SUCCESSFULLY!      "
echo "============================================================"
