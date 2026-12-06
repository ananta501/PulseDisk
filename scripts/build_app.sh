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
    let pad = s * 0.075
    let rect = CGRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
    let radius = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Matte Obsidian Apple Squircle (Image 1 aesthetic)
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let bgColors = [
        NSColor(srgbRed: 0.11, green: 0.125, blue: 0.14, alpha: 1.0).cgColor,
        NSColor(srgbRed: 0.075, green: 0.088, blue: 0.10, alpha: 1.0).cgColor,
        NSColor(srgbRed: 0.055, green: 0.065, blue: 0.078, alpha: 1.0).cgColor
    ] as CFArray
    var bgLocs: [CGFloat] = [0.0, 0.55, 1.0]
    let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: &bgLocs)!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: rect.minX, y: rect.maxY),
        end: CGPoint(x: rect.maxX, y: rect.minY),
        options: []
    )
    ctx.restoreGState()

    // Subtle anodized bezel rim
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.setStrokeColor(NSColor(srgbRed: 0.28, green: 0.32, blue: 0.36, alpha: 0.50).cgColor)
    ctx.setLineWidth(max(1.2, s * 0.014))
    ctx.strokePath()
    ctx.restoreGState()

    // Stacked 3-Layer NAND Flash Silicon Chips (replacing M.2 stick!)
    let chipW = rect.width * 0.52
    let chipH = rect.height * 0.40
    let baseX = s * 0.5 - chipW * 0.5
    let baseY = s * 0.5 - chipH * 0.5 - s * 0.035

    let stackOffsets: [(dx: CGFloat, dy: CGFloat, alpha: CGFloat)] = [
        (0, -s * 0.065, 0.34), // Bottom NAND die
        (0, -s * 0.032, 0.56), // Middle NAND die
        (0, 0,          0.90)  // Top NAND package
    ]

    for (idx, layer) in stackOffsets.enumerated() {
        let cr = CGRect(x: baseX + layer.dx, y: baseY + layer.dy, width: chipW, height: chipH)
        let cp = CGPath(roundedRect: cr, cornerWidth: chipW * 0.14, cornerHeight: chipW * 0.14, transform: nil)
        ctx.saveGState()
        ctx.addPath(cp)
        ctx.setFillColor(NSColor(srgbRed: 0.11, green: 0.135, blue: 0.155, alpha: layer.alpha).cgColor)
        ctx.fillPath()
        ctx.addPath(cp)
        ctx.setStrokeColor(NSColor(srgbRed: 0.34, green: 0.42, blue: 0.46, alpha: layer.alpha * 0.78).cgColor)
        ctx.setLineWidth(max(1.2, s * 0.018))
        ctx.strokePath()

        // Side metallic NAND pins on top & bottom edges of top chip
        if idx == 2 {
            let pinColor = NSColor(srgbRed: 0.34, green: 0.42, blue: 0.46, alpha: 0.65).cgColor
            ctx.setFillColor(pinColor)
            let pinW = max(1.5, s * 0.032)
            let pinH = max(2.0, s * 0.042)
            for p in 0..<4 {
                let frac = (CGFloat(p) + 0.5) / 4.0
                let pxPos = cr.minX + cr.width * (0.14 + 0.72 * frac) - pinW * 0.5
                ctx.fill(CGRect(x: pxPos, y: cr.maxY, width: pinW, height: pinH))
                ctx.fill(CGRect(x: pxPos, y: cr.minY - s * 0.065 - pinH, width: pinW, height: pinH))
            }
            // Subtle inner die silhouette
            let inner = cr.insetBy(dx: chipW * 0.16, dy: chipH * 0.22)
            let ip = CGPath(roundedRect: inner, cornerWidth: inner.width * 0.14, cornerHeight: inner.width * 0.14, transform: nil)
            ctx.addPath(ip)
            ctx.setStrokeColor(NSColor(srgbRed: 0.28, green: 0.36, blue: 0.40, alpha: 0.45).cgColor)
            ctx.setLineWidth(max(1.0, s * 0.012))
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    // Glowing Signal Mint Heartbeat Pulse Line breaking cleanly above the NAND stack
    let mint = NSColor(srgbRed: 0.36, green: 0.90, blue: 0.63, alpha: 1.0).cgColor
    let mintGlow = NSColor(srgbRed: 0.30, green: 0.92, blue: 0.62, alpha: 0.68).cgColor
    let yMid = s * 0.48

    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: max(3.0, s * 0.065), color: mintGlow)
    ctx.setStrokeColor(mint)
    ctx.setLineWidth(max(2.6, s * 0.058))
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    ctx.move(to: CGPoint(x: rect.minX + rect.width * 0.09, y: yMid))
    ctx.addLine(to: CGPoint(x: rect.minX + rect.width * 0.31, y: yMid))
    ctx.addLine(to: CGPoint(x: rect.minX + rect.width * 0.39, y: yMid + rect.height * 0.12))
    ctx.addLine(to: CGPoint(x: rect.minX + rect.width * 0.46, y: yMid - rect.height * 0.17))
    ctx.addLine(to: CGPoint(x: rect.minX + rect.width * 0.55, y: yMid + rect.height * 0.27)) // Spike breaks above top of NAND stack!
    ctx.addLine(to: CGPoint(x: rect.minX + rect.width * 0.63, y: yMid))
    ctx.addLine(to: CGPoint(x: rect.minX + rect.width * 0.91, y: yMid))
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
