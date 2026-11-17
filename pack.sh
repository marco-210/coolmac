#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

echo "=== Building CoolMac (Release) ==="
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
EXEC_NAME=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" Resources/Info.plist)

echo "=== Assembling CoolMac.app ==="
rm -rf CoolMac.app MacFanController.app
mkdir -p CoolMac.app/Contents/MacOS \
         CoolMac.app/Contents/Resources

cp "${BIN_DIR}/MacFanController" "CoolMac.app/Contents/MacOS/${EXEC_NAME}"
cp "${BIN_DIR}/MacFanHelper" CoolMac.app/Contents/MacOS/MacFanHelper
cp Resources/Info.plist CoolMac.app/Contents/Info.plist
printf 'APPL????' > CoolMac.app/Contents/PkgInfo
cp Resources/AppIcon.icns CoolMac.app/Contents/Resources/AppIcon.ns_tmp && mv CoolMac.app/Contents/Resources/AppIcon.ns_tmp CoolMac.app/Contents/Resources/AppIcon.icns

chmod +x CoolMac.app/Contents/MacOS/*

echo "=== Signing Application Bundle ==="
codesign --force --sign - CoolMac.app/Contents/MacOS/MacFanHelper
codesign --force --sign - "CoolMac.app/Contents/MacOS/${EXEC_NAME}"
codesign --force --sign - CoolMac.app
codesign --verify --deep --strict --verbose=2 CoolMac.app

echo "=== Creating DMG Package ==="
rm -rf .dmg_stage MacFanController.dmg CoolMac.dmg
mkdir -p .dmg_stage
cp -R CoolMac.app .dmg_stage/CoolMac.app
ln -s /Applications .dmg_stage/Applications
hdiutil create -volname "CoolMac" -srcfolder .dmg_stage -ov -format UDZO CoolMac.dmg
cp CoolMac.dmg MacFanController.dmg
rm -rf .dmg_stage

SHA256=$(shasum -a 256 CoolMac.dmg | awk '{print $1}')
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)
BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" Resources/Info.plist)
PUBLISHED_AT=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

if [ -d "web" ]; then
  echo "=== Syncing DMG & version.json to web/ ==="
  cp CoolMac.dmg web/CoolMac.dmg
  cp CoolMac.dmg web/MacFanController.dmg
  cat > web/version.json <<EOF
{
  "version": "${VERSION}",
  "build": ${BUILD},
  "downloadURL": "https://coolmac.pages.dev/CoolMac.dmg",
  "sha256": "${SHA256}",
  "publishedAt": "${PUBLISHED_AT}",
  "releaseNotes": "Removed battery Charge Limiter, Sailing, Top Up, and Drain overrides for conflict-free native macOS charging, and reconciled live AppleSMC battery wattage with IOPowerSources status."
}
EOF
fi

echo "=== Packaging Complete ==="
echo "App: $(pwd)/CoolMac.app"
echo "DMG: $(pwd)/CoolMac.dmg"
echo "Version: v${VERSION} (Build ${BUILD})"
echo "SHA-256: ${SHA256}"
