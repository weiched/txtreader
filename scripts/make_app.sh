#!/bin/zsh
# 构建 TXTReader.app：swift release 构建 + 打包 Bundle + 图标 + ad-hoc 签名
set -e
cd "$(dirname "$0")/.."

APP_NAME="阅读器"
BUNDLE_ID="com.local.txtreader"
BUILD_DIR=".build/release"
APP="build/TXTReader.app"

echo "==> swift build -c release"
swift build -c release

echo "==> 生成图标"
ICONSET="build/icon.iconset"
rm -rf "$APP" "$ICONSET"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$ICONSET"

ICON_PNG="build/icon_1024.png"
if command -v swift >/dev/null; then
  swift scripts/make_icon.swift "$ICON_PNG" || true
fi

if [[ -f "$ICON_PNG" ]]; then
  for spec in "16 icon_16x16" "32 icon_16x16@2x" "32 icon_32x32" "64 icon_32x32@2x" \
              "128 icon_128x128" "256 icon_128x128@2x" "256 icon_256x256" "512 icon_256x256@2x" \
              "512 icon_512x512" "1024 icon_512x512@2x"; do
    size=${spec%% *}; name=${spec##* }
    sips -z "$size" "$size" "$ICON_PNG" --out "$ICONSET/$name.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/reader.icns"
else
  echo "警告: 图标生成失败，跳过 icns"
fi

echo "==> 写入 Info.plist"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>zh_CN</string>
    <key>CFBundleDisplayName</key><string>${APP_NAME}</string>
    <key>CFBundleExecutable</key><string>TXTReader</string>
    <key>CFBundleIconFile</key><string>reader</string>
    <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleName</key><string>TXTReader</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.books</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key><string>TXT 文档</string>
            <key>CFBundleTypeRole</key><string>Viewer</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>public.plain-text</string>
            </array>
            <key>CFBundleTypeExtensions</key>
            <array>
                <string>txt</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
PLIST

cp "$BUILD_DIR/TXTReader" "$APP/Contents/MacOS/TXTReader"

echo "==> ad-hoc 签名"
codesign --force --sign - "$APP" 2>/dev/null || true

echo "完成: $APP"
echo "启动: open \"$APP\"  （或在 Finder 双击）"
