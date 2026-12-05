#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT_DIR="$(pwd)"
APP_NAME="PulseDisk"
VERSION="1.2.0"
APP_BUNDLE="${ROOT_DIR}/${APP_NAME}.app"

echo "==> Building ${APP_NAME} v${VERSION} (Release arm64-apple-macosx13.0 for M1–M5 Macs)..."
swift build --disable-sandbox -c release \
    --arch arm64 \
    -Xcc -mmacosx-version-min=13.0 \
    -Xswiftc -target -Xswiftc arm64-apple-macosx13.0 \
    --product "${APP_NAME}"

BIN_PATH="$(swift build --disable-sandbox -c release --arch arm64 --show-bin-path)/${APP_NAME}"

echo "==> Creating self-contained ${APP_NAME}.app bundle structure..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${APP_BUNDLE}/Contents/Resources/bin"
mkdir -p "${APP_BUNDLE}/Contents/Resources/share/smartmontools"
mkdir -p "${APP_BUNDLE}/Contents/Resources/Licenses/smartmontools-7.5"

cp "${BIN_PATH}" "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

echo "==> Embedding portable arm64 smartctl 7.5 + drivedb.h + GPL notices inside ${APP_NAME}.app..."
cp "${ROOT_DIR}/Vendor/smartmontools/bin/smartctl" "${APP_BUNDLE}/Contents/Resources/bin/smartctl"
chmod +x "${APP_BUNDLE}/Contents/Resources/bin/smartctl"
cp "${ROOT_DIR}/Vendor/smartmontools/share/drivedb.h" "${APP_BUNDLE}/Contents/Resources/share/smartmontools/drivedb.h"

cp "${ROOT_DIR}/LICENSE" "${APP_BUNDLE}/Contents/Resources/Licenses/PULSEDISK-GPL-3.0.txt"
cp "${ROOT_DIR}/COMPLIANCE_AND_SAFETY.md" "${APP_BUNDLE}/Contents/Resources/Licenses/COMPLIANCE_AND_SAFETY.md"
cp "${ROOT_DIR}/Licenses/THIRD_PARTY_NOTICES.md" "${APP_BUNDLE}/Contents/Resources/Licenses/THIRD_PARTY_NOTICES.md"
cp "${ROOT_DIR}/Licenses/smartmontools-7.5/COPYING" "${APP_BUNDLE}/Contents/Resources/Licenses/smartmontools-7.5/COPYING"
cp "${ROOT_DIR}/Licenses/smartmontools-7.5/AUTHORS" "${APP_BUNDLE}/Contents/Resources/Licenses/smartmontools-7.5/AUTHORS"
cp "${ROOT_DIR}/Licenses/smartmontools-7.5/README" "${APP_BUNDLE}/Contents/Resources/Licenses/smartmontools-7.5/README"

echo "==> Generating custom macOS AppIcon.icns..."
cat > /tmp/pulsedisk_gen_icon.swift << 'EOF'
import AppKit
import CoreGraphics

func renderIconPNG(px: Int) -> Data {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil,
        width: px,
        height: px,
        bitsPerComponent: 8,
        bytesPerRow: px * 4,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!

    let s = CGFloat(px)
    let pad = s * 0.09
    let rect = CGRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
    let radius = rect.width * 0.225
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()

    let colors = [
        NSColor(srgbRed: 0.08, green: 0.78, blue: 0.56, alpha: 1.0).cgColor,
        NSColor(srgbRed: 0.09, green: 0.50, blue: 0.96, alpha: 1.0).cgColor,
        NSColor(srgbRed: 0.22, green: 0.18, blue: 0.52, alpha: 1.0).cgColor
    ] as CFArray
    var locs: [CGFloat] = [0.0, 0.52, 1.0]
    let grad = CGGradient(colorsSpace: cs, colors: colors, locations: &locs)!
    ctx.drawLinearGradient(
        grad,
        start: CGPoint(x: rect.minX, y: rect.maxY),
        end: CGPoint(x: rect.maxX, y: rect.minY),
        options: []
    )

    let cardW = rect.width * 0.62
    let cardH = rect.height * 0.68
    let cardRect = CGRect(
        x: rect.midX - cardW / 2,
        y: rect.midY - cardH / 2,
        width: cardW,
        height: cardH
    )
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: cardW * 0.18, cornerHeight: cardW * 0.18, transform: nil)
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.03), blur: s * 0.07, color: NSColor(calibratedWhite: 0, alpha: 0.35).cgColor)
    ctx.addPath(cardPath)
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.setStrokeColor(NSColor(srgbRed: 0.98, green: 0.18, blue: 0.28, alpha: 1.0).cgColor)
    ctx.setLineWidth(max(2.0, s * 0.042))
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    let yMid = s * 0.50
    ctx.move(to: CGPoint(x: cardRect.minX + cardW * 0.15, y: yMid))
    ctx.addLine(to: CGPoint(x: cardRect.minX + cardW * 0.34, y: yMid))
    ctx.addLine(to: CGPoint(x: cardRect.minX + cardW * 0.44, y: yMid + cardH * 0.20))
    ctx.addLine(to: CGPoint(x: cardRect.minX + cardW * 0.56, y: yMid - cardH * 0.18))
    ctx.addLine(to: CGPoint(x: cardRect.minX + cardW * 0.66, y: yMid + cardH * 0.08))
    ctx.addLine(to: CGPoint(x: cardRect.minX + cardW * 0.85, y: yMid))
    ctx.strokePath()

    let ledSize = max(3.0, s * 0.048)
    ctx.setFillColor(NSColor(srgbRed: 0.13, green: 0.79, blue: 0.47, alpha: 1.0).cgColor)
    ctx.fillEllipse(in: CGRect(x: cardRect.maxX - cardW * 0.24, y: cardRect.minY + cardH * 0.13, width: ledSize, height: ledSize))
    ctx.restoreGState()

    let cgImg = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: cgImg)
    return rep.representation(using: .png, properties: [:])!
}

let outPath = CommandLine.arguments[1]
let entries: [(String, Int)] = [
    ("ic07", 128),
    ("ic08", 256),
    ("ic09", 512),
    ("ic10", 1024)
]

var chunks = Data()
for (tag, px) in entries {
    let png = renderIconPNG(px: px)
    chunks.append(tag.data(using: .ascii)!)
    var len = UInt32(8 + png.count).bigEndian
    chunks.append(Data(bytes: &len, count: 4))
    chunks.append(png)
}

var icns = Data()
icns.append("icns".data(using: .ascii)!)
var totalLen = UInt32(8 + chunks.count).bigEndian
icns.append(Data(bytes: &totalLen, count: 4))
icns.append(chunks)
try! icns.write(to: URL(fileURLWithPath: outPath))
EOF

swiftc -swift-version 5 /tmp/pulsedisk_gen_icon.swift -o /tmp/pulsedisk_gen_icon
/tmp/pulsedisk_gen_icon "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
rm -f /tmp/pulsedisk_gen_icon.swift /tmp/pulsedisk_gen_icon

cat > "${APP_BUNDLE}/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>PulseDisk</string>
    <key>CFBundleExecutable</key>
    <string>PulseDisk</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.local.pulsedisk</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>PulseDisk</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.2.0</string>
    <key>CFBundleVersion</key>
    <string>120</string>
    <key>NSHumanReadableCopyright</key>
    <string>PulseDisk v1.2.0 — Free &amp; Open Source (GPL-3.0-or-later) · Read-Only M-Series SSD Monitor</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSArchitecturePriority</key>
    <array>
        <string>arm64</string>
    </array>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "${APP_BUNDLE}" 2>/dev/null || true

mkdir -p "${ROOT_DIR}/dist"
rm -f "${ROOT_DIR}/dist/${APP_NAME}-1.0.0-macOS.zip" "${ROOT_DIR}/dist/${APP_NAME}-1.1.0-AppleSilicon-macOS.zip"
STAGE_DIR="/tmp/pulsedisk-release-stage"
rm -rf "${STAGE_DIR}"
mkdir -p "${STAGE_DIR}/PulseDisk-${VERSION}-AppleSilicon"
cp -R "${APP_BUNDLE}" "${STAGE_DIR}/PulseDisk-${VERSION}-AppleSilicon/"
cp "${ROOT_DIR}/README.md" "${ROOT_DIR}/LICENSE" "${ROOT_DIR}/COMPLIANCE_AND_SAFETY.md" "${STAGE_DIR}/PulseDisk-${VERSION}-AppleSilicon/"
cp -R "${ROOT_DIR}/Licenses" "${STAGE_DIR}/PulseDisk-${VERSION}-AppleSilicon/Licenses"

RELEASE_ZIP="${ROOT_DIR}/dist/${APP_NAME}-${VERSION}-AppleSilicon-macOS.zip"
rm -f "${RELEASE_ZIP}"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "${STAGE_DIR}/PulseDisk-${VERSION}-AppleSilicon" "${RELEASE_ZIP}"
rm -rf "${STAGE_DIR}"

(
    cd "${ROOT_DIR}/dist"
    shasum -a 256 "${APP_NAME}-${VERSION}-AppleSilicon-macOS.zip" > SHA256SUMS.txt
)

echo "==> Successfully built self-contained ${APP_BUNDLE} (v${VERSION} · arm64 M1–M5)"
echo "==> Packaged GPL-compliant archive: ${RELEASE_ZIP}"
echo "==> Wrote checksum manifest: ${ROOT_DIR}/dist/SHA256SUMS.txt"
