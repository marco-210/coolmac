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
  sed -i '' -E "s/<span class=\"cmd-hash\">[a-f0-9]{64}<\/span>/<span class=\"cmd-hash\">${SHA256}<\/span>/g" web/index.html
  cat > web/version.json <<EOF
{
  "version": "${VERSION}",
  "build": ${BUILD},
  "downloadURL": "https://coolmac.pages.dev/CoolMac.dmg",
  "sha256": "${SHA256}",
  "publishedAt": "${PUBLISHED_AT}",
  "releaseNotes": "Fixed menu bar icon click responsiveness, added local mouse event monitoring for instant popover toggle and native right-click context menu, eliminated transient popover race condition and NSStatusBarWindow closure."
}
EOF
fi

echo "=== Packaging Complete ==="
echo "App: $(pwd)/CoolMac.app"
echo "DMG: $(pwd)/CoolMac.dmg"
echo "Version: v${VERSION} (Build ${BUILD})"
echo "SHA-256: ${SHA256}"

if [ -d "web" ] && [ "${SKIP_WEB_SYNC:-0}" != "1" ]; then
  echo "=== Deploying to Website (coolmac.pages.dev) ==="
  if command -v bunx >/dev/null 2>&1; then
    bunx wrangler pages deploy web --project-name=coolmac --branch=main --commit-dirty=true
  elif command -v npx >/dev/null 2>&1; then
    npx -y wrangler pages deploy web --project-name=coolmac --branch=main --commit-dirty=true
  else
    echo "⚠️ Warning: neither bunx nor npx found; skipping live web deployment."
  fi
fi

if [ "${SKIP_GITHUB_SYNC:-0}" != "1" ]; then
  echo "=== Syncing Code to GitHub (origin main) ==="
  if command -v git >/dev/null 2>&1 && [ -d ".git" ]; then
    if [ -z "$(git config --get user.email || true)" ]; then
      git config user.name "marco"
      git config user.email "181680905+marco-crypto-debug@users.noreply.github.com"
    fi

    git add -A

    if ! git diff --cached --quiet; then
      COMMIT_MSG="chore(release): repack CoolMac v${VERSION} (Build ${BUILD})"
      git commit -m "$COMMIT_MSG"
      echo "✅ Committed: $COMMIT_MSG"
    else
      echo "ℹ️ Working tree clean; no code changes to commit."
    fi

    git push origin main
    echo "✅ Pushed to GitHub origin main."
  fi

  if command -v gh >/dev/null 2>&1; then
    echo "=== Syncing Release & Visibility to GitHub ==="
    gh repo edit marco-crypto-debug/coolmac --visibility public 2>/dev/null || true

    TAG="v${VERSION}"
    if gh release view "$TAG" >/dev/null 2>&1; then
      echo "Updating release asset for $TAG..."
      gh release upload "$TAG" CoolMac.dmg --clobber
      echo "✅ Updated GitHub release asset for $TAG."
    else
      echo "Creating new release $TAG..."
      gh release create "$TAG" CoolMac.dmg \
        --title "CoolMac v${VERSION} (Build ${BUILD})" \
        --notes "CoolMac v${VERSION} (Build ${BUILD}) production release."
      echo "✅ Created GitHub release $TAG."
    fi
  fi
fi

echo "=== All Sync Pipelines Finished Successfully ==="
