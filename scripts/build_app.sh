#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT_DIR="$(pwd)"
APP_NAME="PulseDisk"
VERSION="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")"
IFS='.' read -r V_MAJ V_MIN V_PAT <<< "${VERSION}"
BUNDLE_BUILD=$((V_MAJ * 10000 + V_MIN * 100 + V_PAT))
APP_BUNDLE="${ROOT_DIR}/${APP_NAME}.app"

echo "==> Building ${APP_NAME} v${VERSION} (build ${BUNDLE_BUILD} · arm64-apple-macosx13.0 for M1–M5 Macs)..."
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

echo "==> Generating Anodized Tachometer macOS AppIcon.icns..."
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
    let pad = s * 0.08
    let rect = CGRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
    let radius = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Space-black anodized Apple Silicon squircle
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let bgColors = [
        NSColor(srgbRed: 0.06, green: 0.09, blue: 0.16, alpha: 1.0).cgColor,
        NSColor(srgbRed: 0.11, green: 0.15, blue: 0.24, alpha: 1.0).cgColor,
        NSColor(srgbRed: 0.04, green: 0.07, blue: 0.13, alpha: 1.0).cgColor
    ] as CFArray
    var bgLocs: [CGFloat] = [0.0, 0.52, 1.0]
    let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: &bgLocs)!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: rect.minX, y: rect.maxY),
        end: CGPoint(x: rect.maxX, y: rect.minY),
        options: []
    )
    ctx.restoreGState()

    // Subtle metallic rim
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.setStrokeColor(NSColor(srgbRed: 0.36, green: 0.45, blue: 0.58, alpha: 0.48).cgColor)
    ctx.setLineWidth(max(1.5, s * 0.018))
    ctx.strokePath()
    ctx.restoreGState()

    // Tachometer track arc (240 degrees)
    let center = CGPoint(x: s * 0.50, y: s * 0.53)
    let gaugeR = rect.width * 0.31
    let startAngle = CGFloat(215.0 * .pi / 180.0)
    let endAngle = CGFloat(-35.0 * .pi / 180.0)
    let activeEndAngle = CGFloat(12.0 * .pi / 180.0)

    ctx.saveGState()
    ctx.setLineCap(.round)
    ctx.setLineWidth(max(3.0, s * 0.068))
    ctx.setStrokeColor(NSColor(srgbRed: 0.22, green: 0.28, blue: 0.38, alpha: 0.90).cgColor)
    ctx.addArc(center: center, radius: gaugeR, startAngle: startAngle, endAngle: endAngle, clockwise: true)
    ctx.strokePath()

    // Glowing emerald-to-cyan speed arc
    ctx.setShadow(offset: .zero, blur: s * 0.045, color: NSColor(srgbRed: 0.06, green: 0.78, blue: 0.65, alpha: 0.55).cgColor)
    ctx.setStrokeColor(NSColor(srgbRed: 0.07, green: 0.80, blue: 0.56, alpha: 1.0).cgColor)
    ctx.addArc(center: center, radius: gaugeR, startAngle: startAngle, endAngle: CGFloat(75.0 * .pi / 180.0), clockwise: true)
    ctx.strokePath()

    ctx.setStrokeColor(NSColor(srgbRed: 0.05, green: 0.70, blue: 0.96, alpha: 1.0).cgColor)
    ctx.addArc(center: center, radius: gaugeR, startAngle: CGFloat(75.0 * .pi / 180.0), endAngle: activeEndAngle, clockwise: true)
    ctx.strokePath()
    ctx.restoreGState()

    // Precision tachometer needle
    ctx.saveGState()
    ctx.setStrokeColor(NSColor.white.cgColor)
    ctx.setLineWidth(max(2.5, s * 0.042))
    ctx.setLineCap(.round)
    let needleAngle = CGFloat(38.0 * .pi / 180.0)
    let needleTip = CGPoint(
        x: center.x + cos(needleAngle) * (gaugeR * 0.74),
        y: center.y + sin(needleAngle) * (gaugeR * 0.74)
    )
    ctx.move(to: center)
    ctx.addLine(to: needleTip)
    ctx.strokePath()

    let hubR = max(3.5, s * 0.055)
    ctx.setFillColor(NSColor(srgbRed: 0.07, green: 0.80, blue: 0.56, alpha: 1.0).cgColor)
    ctx.fillEllipse(in: CGRect(x: center.x - hubR, y: center.y - hubR, width: hubR * 2, height: hubR * 2))
    ctx.restoreGState()

    // NVMe pill badge at bottom
    let pillW = rect.width * 0.42
    let pillH = rect.height * 0.145
    let pillRect = CGRect(x: s * 0.5 - pillW / 2, y: rect.minY + rect.height * 0.11, width: pillW, height: pillH)
    let pillPath = CGPath(roundedRect: pillRect, cornerWidth: pillH * 0.45, cornerHeight: pillH * 0.45, transform: nil)
    ctx.saveGState()
    ctx.addPath(pillPath)
    ctx.setFillColor(NSColor(srgbRed: 0.05, green: 0.65, blue: 0.92, alpha: 0.22).cgColor)
    ctx.fillPath()
    ctx.addPath(pillPath)
    ctx.setStrokeColor(NSColor(srgbRed: 0.22, green: 0.74, blue: 0.97, alpha: 0.45).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()
    ctx.restoreGState()

    let gCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = gCtx
    let font = NSFont.monospacedSystemFont(ofSize: pillH * 0.66, weight: .bold)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor(srgbRed: 0.40, green: 0.84, blue: 1.0, alpha: 1.0)
    ]
    let str = "NVMe" as NSString
    let textSize = str.size(withAttributes: attrs)
    let drawY = pillRect.midY - (abs(font.descender) + font.capHeight * 0.5)
    str.draw(at: NSPoint(x: pillRect.midX - textSize.width / 2, y: drawY), withAttributes: attrs)
    NSGraphicsContext.restoreGraphicsState()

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

cat > "${APP_BUNDLE}/Contents/Info.plist" << PLIST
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
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUNDLE_BUILD}</string>
    <key>NSHumanReadableCopyright</key>
    <string>PulseDisk v${VERSION} — Free &amp; Open Source (GPL-3.0-or-later) · Apple Silicon SSD Utility</string>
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
rm -f "${ROOT_DIR}"/dist/${APP_NAME}-*-macOS.zip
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
