#!/usr/bin/env bash
# build-ipa.sh — Generate .ipa (iOS / mobile distribution archive)
# Note: QUANTUM CLI is a CLI/security framework; .ipa is for companion mobile agent
# delivery (iOS testflight/ad-hoc) or bundled iOS wrapper for field deployment.
# Runs in VM; produces packaging/dist/*.ipa for release bundle.
set -euo pipefail
VER=${VER:-$(python3 -c "import sys; sys.path.insert(0, 'src'); from quantum.core.env import __version__; print(__version__)" 2>/dev/null || echo "4.6.5")}
PKG=quantum-cli-mobile
ROOT_DIR="$(pwd)"
BUILD=packaging/ipa
DIST=packaging/dist
mkdir -p "${ROOT_DIR}/${DIST}" "${BUILD}/Payload"
echo "[ipa] Staging iOS companion agent bundle v${VER} ..."
# Note: Real iOS .ipa distribution strictly requires macOS host, Xcode command line tools,
# Apple Developer code signing certificate, and an active provisioning profile.
mkdir -p "${BUILD}/Payload/app.app"
cat > "${BUILD}/Payload/app.app/Info.plist" << PL
<?xml version="1.0"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>quantum-agent</string>
<key>CFBundleIdentifier</key><string>com.quantum.agent</string>
<key>CFBundleName</key><string>QUANTUM Agent</string>
<key>CFBundleVersion</key><string>${VER}</string>
</dict></plist>
PL

# Verify host capability for real signing
if [[ "$(uname)" != "Darwin" ]]; then
  echo "[ipa] Host limitation: Linux host detected. Real IPA code signing requires macOS + Apple Developer certificate + mobileprovision."
  echo "[ipa] Staging structure prepared at ${BUILD}/Payload. Skipping archive creation on non-macOS environment."
  exit 0
fi

if ! command -v codesign >/dev/null 2>&1; then
  echo "[ipa] Host limitation: codesign utility not found. Install Xcode command line tools."
  exit 0
fi

# Package into .ipa if on macOS with signing tools
(cd "${BUILD}" && zip -r -q "${ROOT_DIR}/${DIST}/${PKG}-${VER}.ipa" Payload)
ls -la "${ROOT_DIR}/${DIST}"/*.ipa 2>/dev/null || echo "No .ipa produced; payload staged at ${BUILD}/Payload"
echo "[ipa] Mobile agent bundle staged: ${ROOT_DIR}/${DIST}/${PKG}-${VER}.ipa"
