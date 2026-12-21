#!/bin/sh
# Builds Grove.app (ad-hoc signed), installs it to /Applications and links the `grove` CLI onto PATH.
set -e
cd "$(dirname "$0")/.."
swift build -c release
APP=Grove.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Grove "$APP/Contents/MacOS/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.grove</string>
  <key>CFBundleName</key><string>Grove</string>
  <key>CFBundleDisplayName</key><string>Grove</string>
  <key>CFBundleExecutable</key><string>Grove</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>CFBundleDocumentTypes</key><array><dict>
    <key>CFBundleTypeName</key><string>Folder</string>
    <key>CFBundleTypeRole</key><string>Viewer</string>
    <key>LSItemContentTypes</key><array><string>public.folder</string></array>
  </dict></array>
</dict></plist>
PL
codesign --force --deep -s - "$APP"
pkill -x Grove 2>/dev/null || true
rm -rf "/Applications/$APP"; cp -R "$APP" /Applications/
echo "installed /Applications/$APP"

# CLI: prefer a bin dir that is already on PATH and writable.
for dir in /opt/homebrew/bin /usr/local/bin "$HOME/.local/bin"; do
  if [ -d "$dir" ] && [ -w "$dir" ]; then
    ln -sf "$PWD/Scripts/grove" "$dir/grove"
    echo "linked $dir/grove"
    break
  fi
done
