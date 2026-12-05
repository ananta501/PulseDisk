#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT_DIR="$(pwd)"
APP_NAME="PulseDisk"
VERSION="1.0.0"
APP_BUNDLE="${ROOT_DIR}/${APP_NAME}.app"

echo "==> Building ${APP_NAME} (Release via SwiftPM)..."
swift build --disable-sandbox -c release --product "${APP_NAME}"
BIN_PATH="$(swift build --disable-sandbox -c release --show-bin-path)/${APP_NAME}"

echo "==> Creating ${APP_NAME}.app bundle structure..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${APP_BUNDLE}/Contents/Resources"

cp "${BIN_PATH}" "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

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

    // White SSD enclosure card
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

    // Coral ECG health pulse line across SSD card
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

    // Status LED dot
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
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>100</string>
    <key>NSHumanReadableCopyright</key>
    <string>PulseDisk v1.0.0 — 100% Free &amp; Strictly Read-Only SSD Monitor</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "${APP_BUNDLE}" 2>/dev/null || true

mkdir -p "${ROOT_DIR}/dist"
RELEASE_ZIP="${ROOT_DIR}/dist/${APP_NAME}-${VERSION}-macOS.zip"
rm -f "${RELEASE_ZIP}"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "${APP_BUNDLE}" "${RELEASE_ZIP}"

(
    cd "${ROOT_DIR}/dist"
    shasum -a 256 "${APP_NAME}-${VERSION}-macOS.zip" > SHA256SUMS.txt
)

echo "==> Successfully built ${APP_BUNDLE} (v${VERSION})"
echo "==> Packaged distributable archive: ${RELEASE_ZIP}"
echo "==> Wrote checksum manifest: ${ROOT_DIR}/dist/SHA256SUMS.txt"
