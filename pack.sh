#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)
BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" Resources/Info.plist)
EXEC_NAME=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" Resources/Info.plist)
PUBLISHED_AT=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

echo "=================================================="
echo " Building CoolMac v${VERSION} (Build ${BUILD})"
echo "=================================================="

echo "=== 1. Building CoolMac Standard (Low Power Release) ==="
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

echo "=== Assembling CoolMac.app (Low Power) ==="
rm -rf CoolMac.app MacFanController.app
mkdir -p CoolMac.app/Contents/MacOS \
         CoolMac.app/Contents/Resources

cp "${BIN_DIR}/MacFanController" "CoolMac.app/Contents/MacOS/${EXEC_NAME}"
cp "${BIN_DIR}/MacFanHelper" CoolMac.app/Contents/MacOS/MacFanHelper
cp Resources/Info.plist CoolMac.app/Contents/Info.plist
printf 'APPL????' > CoolMac.app/Contents/PkgInfo
cp Resources/AppIcon.icns CoolMac.app/Contents/Resources/AppIcon.ns_tmp && mv CoolMac.app/Contents/Resources/AppIcon.ns_tmp CoolMac.app/Contents/Resources/AppIcon.icns
chmod +x CoolMac.app/Contents/MacOS/*

echo "=== Signing CoolMac.app ==="
codesign --force --sign - CoolMac.app/Contents/MacOS/MacFanHelper
codesign --force --sign - "CoolMac.app/Contents/MacOS/${EXEC_NAME}"
codesign --force --sign - CoolMac.app
codesign --verify --deep --strict --verbose=2 CoolMac.app

echo "=== Creating CoolMac.dmg (Low Power Package) ==="
rm -rf .dmg_stage MacFanController.dmg CoolMac.dmg
mkdir -p .dmg_stage
cp -R CoolMac.app .dmg_stage/CoolMac.app
ln -s /Applications .dmg_stage/Applications
hdiutil create -volname "CoolMac" -srcfolder .dmg_stage -ov -format UDZO CoolMac.dmg
cp CoolMac.dmg MacFanController.dmg
rm -rf .dmg_stage

SHA256_LOW=$(shasum -a 256 CoolMac.dmg | awk '{print $1}')
echo "✅ CoolMac.dmg SHA-256: ${SHA256_LOW}"

echo "=== 2. Building CoolMac Boost (High Power Release) ==="
swift build -c release -Xswiftc -DCOOLMAC_BOOST

echo "=== Assembling CoolMac Boost.app (High Power) ==="
rm -rf "CoolMac Boost.app" "CoolMac-Boost.app"
mkdir -p "CoolMac Boost.app/Contents/MacOS" \
         "CoolMac Boost.app/Contents/Resources"

cp "${BIN_DIR}/MacFanController" "CoolMac Boost.app/Contents/MacOS/${EXEC_NAME}"
cp "${BIN_DIR}/MacFanHelper" "CoolMac Boost.app/Contents/MacOS/MacFanHelper"
cp Resources/Info-Boost.plist "CoolMac Boost.app/Contents/Info.plist"
printf 'APPL????' > "CoolMac Boost.app/Contents/PkgInfo"
cp Resources/AppIcon.icns "CoolMac Boost.app/Contents/Resources/AppIcon.icns"
chmod +x "CoolMac Boost.app/Contents/MacOS"/*

echo "=== Signing CoolMac Boost.app ==="
codesign --force --sign - "CoolMac Boost.app/Contents/MacOS/MacFanHelper"
codesign --force --sign - "CoolMac Boost.app/Contents/MacOS/${EXEC_NAME}"
codesign --force --sign - "CoolMac Boost.app"
codesign --verify --deep --strict --verbose=2 "CoolMac Boost.app"

echo "=== Creating CoolMac-Boost.dmg (High Power Package) ==="
rm -rf .dmg_stage_boost CoolMac-Boost.dmg
mkdir -p .dmg_stage_boost
cp -R "CoolMac Boost.app" .dmg_stage_boost/
ln -s /Applications .dmg_stage_boost/Applications
hdiutil create -volname "CoolMac Boost" -srcfolder .dmg_stage_boost -ov -format UDZO CoolMac-Boost.dmg
rm -rf .dmg_stage_boost

SHA256_BOOST=$(shasum -a 256 CoolMac-Boost.dmg | awk '{print $1}')
echo "✅ CoolMac-Boost.dmg SHA-256: ${SHA256_BOOST}"

if [ -d "web" ]; then
  echo "=== 3. Syncing Both DMGs & version.json to web/ ==="
  cp CoolMac.dmg web/CoolMac.dmg
  cp CoolMac.dmg web/MacFanController.dmg
  cp CoolMac-Boost.dmg web/CoolMac-Boost.dmg

  # Update SHA-256 hashes in HTML
  sed -i '' -E "s/<span class=\"cmd-hash cmd-hash-low\">[a-f0-9]*<\/span>/<span class=\"cmd-hash cmd-hash-low\">${SHA256_LOW}<\/span>/g" web/index.html
  sed -i '' -E "s/<span class=\"cmd-hash cmd-hash-boost\">[a-f0-9]*<\/span>/<span class=\"cmd-hash cmd-hash-boost\">${SHA256_BOOST}<\/span>/g" web/index.html
  sed -i '' -E "s/<span class=\"cmd-hash\">[a-f0-9]*<\/span>/<span class=\"cmd-hash\">${SHA256_LOW}<\/span>/g" web/index.html

  if [ -f "web/boost/index.html" ]; then
    sed -i '' -E "s/<span class=\"cmd-hash cmd-hash-boost\">[a-f0-9]*<\/span>/<span class=\"cmd-hash cmd-hash-boost\">${SHA256_BOOST}<\/span>/g" web/boost/index.html
  fi

  cat > web/version.json <<EOF
{
  "version": "${VERSION}",
  "build": ${BUILD},
  "publishedAt": "${PUBLISHED_AT}",
  "downloadURL": "https://coolmac.pages.dev/CoolMac.dmg",
  "sha256": "${SHA256_LOW}",
  "editions": {
    "lowPower": {
      "name": "CoolMac (Low Power)",
      "downloadURL": "https://coolmac.pages.dev/CoolMac.dmg",
      "sha256": "${SHA256_LOW}",
      "pollingInterval": "5.0s",
      "description": "Optimized for battery life and whisper-quiet operation with adaptive 5.0s background polling."
    },
    "highPower": {
      "name": "CoolMac Boost (High Power)",
      "downloadURL": "https://coolmac.pages.dev/CoolMac-Boost.dmg",
      "sha256": "${SHA256_BOOST}",
      "pollingInterval": "1.0s",
      "github": "https://github.com/marco-crypto-debug/boost",
      "description": "Engineered for maximum sustained thermal cooling and real-time 1.0s SMC telemetry loop."
    }
  },
  "releaseNotes": "CoolMac v${VERSION} (Build ${BUILD}): Features separated Low Power Edition (5.0s eco polling) and High Power Boost Edition (1.0s real-time loop), with dedicated web showcase and public GitHub repository."
}
EOF
fi

echo "=== Packaging Complete ==="
echo "Low Power DMG:  $(pwd)/CoolMac.dmg (${SHA256_LOW})"
echo "High Power DMG: $(pwd)/CoolMac-Boost.dmg (${SHA256_BOOST})"

if [ -d "web" ] && [ "${SKIP_WEB_SYNC:-0}" != "1" ]; then
  echo "=== 4. Deploying to Website (coolmac.pages.dev) ==="
  if command -v bunx >/dev/null 2>&1; then
    bunx wrangler pages deploy web --project-name=coolmac --branch=main --commit-dirty=true
  elif command -v npx >/dev/null 2>&1; then
    npx -y wrangler pages deploy web --project-name=coolmac --branch=main --commit-dirty=true
  else
    echo "⚠️ Warning: neither bunx nor npx found; skipping live web deployment."
  fi
fi

if [ "${SKIP_GITHUB_SYNC:-0}" != "1" ]; then
  echo "=== 5. Syncing Code to GitHub (coolmac & boost) ==="
  if command -v git >/dev/null 2>&1 && [ -d ".git" ]; then
    if [ -z "$(git config --get user.email || true)" ]; then
      git config user.name "marco"
      git config user.email "181680905+marco-crypto-debug@users.noreply.github.com"
    fi

    git rm -r --cached "CoolMac Boost.app" 2>/dev/null || true
    git add -A

    if ! git diff --cached --quiet; then
      COMMIT_MSG="chore(release): release Low Power & High Power Boost editions v${VERSION} (Build ${BUILD})"
      git commit -m "$COMMIT_MSG"
      echo "✅ Committed: $COMMIT_MSG"
    else
      echo "ℹ️ Working tree clean; no code changes to commit."
    fi

    git push origin main 2>/dev/null && echo "✅ Pushed to GitHub origin main (coolmac)." || echo "⚠️ Warning: git push origin failed (offline or remote access denied); continuing."

    echo "=== Syncing to Boost GitHub Remote ==="
    git remote add boost https://github.com/marco-crypto-debug/boost.git 2>/dev/null || git remote set-url boost https://github.com/marco-crypto-debug/boost.git
    git push boost main 2>/dev/null && echo "✅ Pushed to GitHub boost remote." || echo "⚠️ Warning: git push boost failed (offline or remote access denied); continuing."
  fi

  if command -v gh >/dev/null 2>&1; then
    echo "=== 6. Syncing Releases to GitHub (coolmac & boost) ==="
    # 1. coolmac repo
    gh repo edit marco-crypto-debug/coolmac --visibility public 2>/dev/null || true
    TAG="v${VERSION}"
    if gh release view "$TAG" --repo marco-crypto-debug/coolmac >/dev/null 2>&1; then
      echo "Updating release assets on coolmac for $TAG..."
      gh release upload "$TAG" CoolMac.dmg CoolMac-Boost.dmg --repo marco-crypto-debug/coolmac --clobber 2>/dev/null && echo "✅ Updated coolmac release assets for $TAG." || echo "⚠️ Note: gh release upload skipped (remote error)."
    else
      echo "Creating new release $TAG on coolmac..."
      gh release create "$TAG" CoolMac.dmg CoolMac-Boost.dmg \
        --repo marco-crypto-debug/coolmac \
        --title "CoolMac v${VERSION} (Build ${BUILD})" \
        --notes "CoolMac v${VERSION} (Build ${BUILD}) production release: includes Low Power Edition (CoolMac.dmg) and High Power Boost Edition (CoolMac-Boost.dmg)." 2>/dev/null && echo "✅ Created coolmac release $TAG." || echo "⚠️ Note: gh release create skipped (remote error)."
    fi

    # 2. boost repo
    gh repo edit marco-crypto-debug/boost --visibility public 2>/dev/null || true
    if gh release view "$TAG" --repo marco-crypto-debug/boost >/dev/null 2>&1; then
      echo "Updating release asset on marco-crypto-debug/boost for $TAG..."
      gh release upload "$TAG" CoolMac-Boost.dmg --repo marco-crypto-debug/boost --clobber 2>/dev/null && echo "✅ Updated boost release asset for $TAG." || echo "⚠️ Note: gh release upload skipped (remote error)."
    else
      echo "Creating new release $TAG on marco-crypto-debug/boost..."
      gh release create "$TAG" CoolMac-Boost.dmg \
        --repo marco-crypto-debug/boost \
        --title "CoolMac Boost v${VERSION} (Build ${BUILD})" \
        --notes "CoolMac Boost (High Power Edition) production release featuring 1.0s real-time telemetry loop, instant thermal spike cooling, and unlocked fan performance." 2>/dev/null && echo "✅ Created boost release $TAG." || echo "⚠️ Note: gh release create skipped (remote error)."
    fi
  fi
fi

echo "=== All Packaging and Deployment Pipelines Finished Successfully ==="
