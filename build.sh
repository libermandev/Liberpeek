#!/bin/sh
# Builds LFS.app next to this script.
set -e
cd "$(dirname "$0")"
swift build -c release
rm -rf LFS.app .build/AppIcon.iconset
mkdir -p LFS.app/Contents/MacOS LFS.app/Contents/Resources .build/AppIcon.iconset
for s in 16 32 128 256 512; do
  sips -z $s $s Resources/AppIcon.png --out .build/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
  sips -z $((s*2)) $((s*2)) Resources/AppIcon.png --out .build/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns .build/AppIcon.iconset -o LFS.app/Contents/Resources/AppIcon.icns
cp "$(swift build -c release --show-bin-path)/LFS" LFS.app/Contents/MacOS/
cp Resources/foot.svg LFS.app/Contents/Resources/
cat > LFS.app/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>LFS</string>
<key>CFBundleExecutable</key><string>LFS</string>
<key>CFBundleIdentifier</key><string>local.lfs</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - LFS.app
