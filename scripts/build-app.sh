#!/bin/zsh
# Собирает Meant.app (Release) в build/ и копирует в dist/. Падает, если сборка не прошла.
cd "${0:A:h}/.." || exit 1
config=${1:-Release}
log=build/xcodebuild.log
mkdir -p build dist
if ! xcodebuild -project Meant.xcodeproj -scheme Meant -configuration "$config" -derivedDataPath build/DerivedData \
     -destination 'platform=macOS,arch=arm64' build >"$log" 2>&1; then
  grep -E "error:|Error:" "$log" | grep -v "^Command line" | sort -u | cut -c1-320 | head -40
  exit 1
fi
grep -E "warning:" "$log" | grep -v "Packages/MeantKit\|ld: warning" | sort -u | cut -c1-240 | head -20
app="build/DerivedData/Build/Products/$config/Meant.app"
rm -rf dist/Meant.app && cp -R "$app" dist/Meant.app
echo "built: dist/Meant.app ($(du -sh dist/Meant.app | cut -f1))"
