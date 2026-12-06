#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")"
APP_BUNDLE="${ROOT_DIR}/PulseDisk.app"
DIST_DIR="${ROOT_DIR}/dist"
DMG_NAME="PulseDisk-${VERSION}-AppleSilicon-macOS.dmg"
DMG_PATH="${DIST_DIR}/${DMG_NAME}"

if [[ ! -d "${APP_BUNDLE}" ]]; then
    echo "==> PulseDisk.app not found; building v${VERSION} first..."
    "${ROOT_DIR}/scripts/build_app.sh"
fi

mkdir -p "${DIST_DIR}"
STAGE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/pulsedisk-dmg-stage.XXXXXX")"
trap 'rm -rf "${STAGE_DIR}"' EXIT

echo "==> Staging PulseDisk v${VERSION} drag-to-Applications DMG..."
cp -R "${APP_BUNDLE}" "${STAGE_DIR}/PulseDisk.app"
ln -s /Applications "${STAGE_DIR}/Applications"
if [[ -f "${ROOT_DIR}/LICENSE" ]]; then
    cp "${ROOT_DIR}/LICENSE" "${STAGE_DIR}/LICENSE.txt"
fi

rm -f "${DMG_PATH}"
hdiutil create \
    -volname "PulseDisk ${VERSION}" \
    -srcfolder "${STAGE_DIR}" \
    -ov \
    -format UDZO \
    -imagekey zlib-level=9 \
    "${DMG_PATH}" >/dev/null

echo "==> Created drag-to-Applications DMG: ${DMG_PATH}"

# Refresh SHA256SUMS.txt covering both ZIP and DMG archives
(
    cd "${DIST_DIR}"
    shasum -a 256 PulseDisk-"${VERSION}"-AppleSilicon-macOS.* > SHA256SUMS.txt
)
echo "==> Updated checksum manifest: ${DIST_DIR}/SHA256SUMS.txt"
cat "${DIST_DIR}/SHA256SUMS.txt"
