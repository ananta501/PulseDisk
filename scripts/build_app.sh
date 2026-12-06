#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT_DIR="$(pwd)"
APP_NAME="PulseDisk"
VERSION="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")"
IFS='.' read -r V_MAJ V_MIN V_PAT <<< "${VERSION}"
BUNDLE_BUILD=$((V_MAJ * 10000 + V_MIN * 100 + V_PAT))
APP_BUNDLE="${ROOT_DIR}/${APP_NAME}.app"

SDK_VER="$(xcrun --show-sdk-version)"
echo "==> Building ${APP_NAME} v${VERSION} (build ${BUNDLE_BUILD} · arm64 minos 13.0 · sdk ${SDK_VER} for M1–M5 & macOS 26+ Liquid Glass)..."
swift build --disable-sandbox -c release \
    --arch arm64 \
    -Xcc -mmacosx-version-min=13.0 \
    -Xswiftc -target -Xswiftc arm64-apple-macosx13.0 \
    -Xlinker -platform_version -Xlinker macos -Xlinker 13.0 -Xlinker "${SDK_VER}" \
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

echo "==> Generating Signal Mint Stacked-NAND Pulse macOS AppIcon.icns..."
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
    let pad = s * 0.045
    let rect = CGRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
    let radius = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Bold Vibrant Vermilion-Orange -> Tangerine-Amber Squircle (Reference Image 1 Gradation)
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let bgColors = [
        NSColor(srgbRed: 0.90, green: 0.25, blue: 0.11, alpha: 1.0).cgColor,
        NSColor(srgbRed: 0.95, green: 0.42, blue: 0.12, alpha: 1.0).cgColor,
        NSColor(srgbRed: 0.97, green: 0.58, blue: 0.14, alpha: 1.0).cgColor
    ] as CFArray
    var bgLocs: [CGFloat] = [0.0, 0.48, 1.0]
    let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: &bgLocs)!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: rect.minX, y: rect.minY),
        end: CGPoint(x: rect.maxX, y: rect.maxY),
        options: []
    )

    // Crisp 45-degree diagonal long-shadow cast down-left from the 2-Stack NAND IC (matching Image 1!)
    let chipW = rect.width * 0.48
    let chipH = rect.height * 0.42
    let centerX = s * 0.5
    let centerY = s * 0.5
    let stepY = rect.height * 0.068

    let topChipRect = CGRect(
        x: centerX - chipW * 0.5,
        y: centerY - chipH * 0.5 + stepY * 0.65,
        width: chipW,
        height: chipH
    )
    let botChipRect = CGRect(
        x: centerX - chipW * 0.5,
        y: centerY - chipH * 0.5 - stepY * 0.75,
        width: chipW,
        height: chipH
    )

    let shadowPath = CGMutablePath()
    shadowPath.move(to: CGPoint(x: topChipRect.minX + chipW * 0.06, y: topChipRect.maxY - chipH * 0.06))
    shadowPath.addLine(to: CGPoint(x: topChipRect.maxX - chipW * 0.06, y: topChipRect.maxY - chipH * 0.08))
    shadowPath.addLine(to: CGPoint(x: botChipRect.maxX - chipW * 0.06, y: botChipRect.minY + chipH * 0.08))
    shadowPath.addLine(to: CGPoint(x: botChipRect.maxX - rect.width * 0.85, y: botChipRect.minY - rect.height * 0.85))
    shadowPath.addLine(to: CGPoint(x: topChipRect.minX - rect.width * 0.85, y: topChipRect.maxY - rect.height * 0.85))
    shadowPath.closeSubpath()

    ctx.saveGState()
    ctx.addPath(shadowPath)
    let shadowColors = [
        NSColor(srgbRed: 0.62, green: 0.14, blue: 0.04, alpha: 0.36).cgColor,
        NSColor(srgbRed: 0.55, green: 0.12, blue: 0.03, alpha: 0.06).cgColor
    ] as CFArray
    var shadowLocs: [CGFloat] = [0.0, 1.0]
    let shadowGrad = CGGradient(colorsSpace: cs, colors: shadowColors, locations: &shadowLocs)!
    ctx.clip()
    ctx.drawLinearGradient(
        shadowGrad,
        start: CGPoint(x: centerX, y: centerY),
        end: CGPoint(x: rect.minX, y: rect.minY),
        options: []
    )
    ctx.restoreGState()

    // Left & Right Gull-Wing Metallic IC Pins (inspired by TSOP NAND flash package in Image 2)
    let pinCount = 4
    let pinW = max(2.2, s * 0.056)
    let pinH = max(1.8, s * 0.036)
    let drawPins: (CGRect, CGFloat) -> Void = { cr, alpha in
        ctx.saveGState()
        ctx.setFillColor(NSColor(srgbRed: 0.94, green: 0.95, blue: 0.97, alpha: alpha).cgColor)
        for p in 0..<pinCount {
            let frac = (CGFloat(p) + 0.5) / CGFloat(pinCount)
            let py = cr.minY + cr.height * (0.14 + 0.72 * frac) - pinH * 0.5
            let leftPin = CGPath(roundedRect: CGRect(x: cr.minX - pinW + s * 0.01, y: py, width: pinW, height: pinH), cornerWidth: pinH * 0.35, cornerHeight: pinH * 0.35, transform: nil)
            let rightPin = CGPath(roundedRect: CGRect(x: cr.maxX - s * 0.01, y: py, width: pinW, height: pinH), cornerWidth: pinH * 0.35, cornerHeight: pinH * 0.35, transform: nil)
            ctx.addPath(leftPin)
            ctx.addPath(rightPin)
            ctx.fillPath()
        }
        ctx.restoreGState()
    }

    // 2-Layer Centered NAND Flash Chip Stack (Bottom Die + Top IC Package)
    let stackLayers: [(rect: CGRect, topColor: NSColor, botColor: NSColor, pinAlpha: CGFloat, isTop: Bool)] = [
        (botChipRect,
         NSColor(srgbRed: 0.87, green: 0.88, blue: 0.90, alpha: 1.0),
         NSColor(srgbRed: 0.74, green: 0.76, blue: 0.80, alpha: 1.0),
         0.55,
         false),
        (topChipRect,
         NSColor(srgbRed: 1.00, green: 1.00, blue: 1.00, alpha: 1.0),
         NSColor(srgbRed: 0.90, green: 0.91, blue: 0.93, alpha: 1.0),
         0.92,
         true)
    ]

    for layer in stackLayers {
        drawPins(layer.rect, layer.pinAlpha)

        let cr = layer.rect
        let crRadius = chipH * 0.16
        let cp = CGPath(roundedRect: cr, cornerWidth: crRadius, cornerHeight: crRadius, transform: nil)

        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -max(1.2, s * 0.014)),
            blur: max(2.4, s * 0.028),
            color: NSColor(srgbRed: 0.42, green: 0.10, blue: 0.03, alpha: 0.28).cgColor
        )
        ctx.addPath(cp)
        ctx.setFillColor(layer.topColor.cgColor)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(cp)
        ctx.clip()
        let lColors = [layer.topColor.cgColor, layer.botColor.cgColor] as CFArray
        var lLocs: [CGFloat] = [0.0, 1.0]
        let lGrad = CGGradient(colorsSpace: cs, colors: lColors, locations: &lLocs)!
        ctx.drawLinearGradient(
            lGrad,
            start: CGPoint(x: cr.minX, y: cr.maxY),
            end: CGPoint(x: cr.maxX, y: cr.minY),
            options: []
        )
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(cp)
        ctx.setStrokeColor(NSColor(white: 1.0, alpha: layer.isTop ? 0.80 : 0.45).cgColor)
        ctx.setLineWidth(max(1.0, s * 0.011))
        ctx.strokePath()
        ctx.restoreGState()

        // Subtle Pin-1 orientation dot in bottom-left corner of top NAND chip (like Image 2!)
        if layer.isTop {
            let dotR = max(2.0, s * 0.022)
            let dotRect = CGRect(x: cr.minX + chipW * 0.11, y: cr.minY + chipH * 0.13, width: dotR * 2, height: dotR * 2)
            ctx.saveGState()
            ctx.setFillColor(NSColor(srgbRed: 0.92, green: 0.34, blue: 0.12, alpha: 0.35).cgColor)
            ctx.fillEllipse(in: dotRect)
            ctx.restoreGState()
        }
    }

    // Compact, proportional Vermilion-Orange Heartbeat Pulse centered cleanly inside the top NAND chip
    let pulseMidY = topChipRect.midY + chipH * 0.02
    let pLeft = topChipRect.minX + chipW * 0.17
    let pW = chipW * 0.66

    ctx.saveGState()
    ctx.setStrokeColor(NSColor(srgbRed: 0.92, green: 0.33, blue: 0.12, alpha: 1.0).cgColor)
    ctx.setLineWidth(max(2.0, s * 0.040))
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    ctx.move(to: CGPoint(x: pLeft, y: pulseMidY))
    ctx.addLine(to: CGPoint(x: pLeft + pW * 0.24, y: pulseMidY))
    ctx.addLine(to: CGPoint(x: pLeft + pW * 0.36, y: pulseMidY + chipH * 0.14))
    ctx.addLine(to: CGPoint(x: pLeft + pW * 0.48, y: pulseMidY - chipH * 0.18))
    ctx.addLine(to: CGPoint(x: pLeft + pW * 0.62, y: pulseMidY + chipH * 0.22))
    ctx.addLine(to: CGPoint(x: pLeft + pW * 0.74, y: pulseMidY))
    ctx.addLine(to: CGPoint(x: pLeft + pW, y: pulseMidY))
    ctx.strokePath()
    ctx.restoreGState()

    ctx.restoreGState() // End squircle clip

    // Subtle specular glass rim around the square icon
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.setStrokeColor(NSColor(white: 1.0, alpha: 0.26).cgColor)
    ctx.setLineWidth(max(1.2, s * 0.012))
    ctx.strokePath()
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
