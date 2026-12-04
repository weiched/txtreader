#!/bin/zsh
# 构建 TXTReader.app 并制作 DMG：
#   swift release 构建（arm64 + x86_64 通用二进制）→ Bundle → 图标 → ad-hoc 签名 → DMG
set -e
cd "$(dirname "$0")/.."

APP_NAME="阅读器"
BUNDLE_ID="com.local.txtreader"
APP_VERSION="1.0.0"
BUILD_DIR=".build/release"
APP="build/TXTReader.app"

echo "==> swift build -c release (arm64)"
swift build -c release
# 该工程的 SPM 构建目录为自定义路径，两种架构共用 .build/release 入口，
# 因此每个架构构建完成后必须立即取出二进制，再合并
mkdir -p build
cp "$BUILD_DIR/TXTReader" "build/TXTReader-arm64.tmp"

echo "==> swift build -c release (x86_64，合并通用二进制)"
BIN="$BUILD_DIR/TXTReader"
ARCH_TAG="arm64"
if swift build -c release --arch x86_64 >/dev/null 2>&1 && file "$BUILD_DIR/TXTReader" | grep -q x86_64; then
    cp "$BUILD_DIR/TXTReader" "build/TXTReader-x86_64.tmp"
    lipo -create -output build/TXTReader-universal "build/TXTReader-arm64.tmp" "build/TXTReader-x86_64.tmp"
    BIN="build/TXTReader-universal"
    ARCH_TAG="universal"
    echo "    通用二进制完成: $(lipo -info build/TXTReader-universal)"
else
    echo "    警告: x86_64 交叉编译失败，仅打包 arm64"
    BIN="build/TXTReader-arm64.tmp"
fi
rm -f build/TXTReader-arm64.tmp build/TXTReader-x86_64.tmp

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

echo "==> 写入 Info.plist (v$APP_VERSION)"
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
    <key>CFBundleShortVersionString</key><string>${APP_VERSION}</string>
    <key>CFBundleVersion</key><string>${APP_VERSION}</string>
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

cp "$BIN" "$APP/Contents/MacOS/TXTReader"

echo "==> ad-hoc 签名"
codesign --force --sign - "$APP" 2>/dev/null || true

echo "==> 制作 DMG（拖入 Applications 安装式）"
DMG_STAGING="build/dmg-staging"
rm -rf "$DMG_STAGING"
mkdir -p "$DMG_STAGING"
cp -R "$APP" "$DMG_STAGING/"
ln -s /Applications "$DMG_STAGING/Applications"
DMG="build/TXTReader-${APP_VERSION}-macOS-14-${ARCH_TAG}.dmg"
rm -f "$DMG"
hdiutil create -volname "TXTReader" -srcfolder "$DMG_STAGING" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$DMG_STAGING"

echo "完成: $APP"
echo "DMG : $DMG  ($(du -h "$DMG" | cut -f1 | tr -d ' '))"
echo "启动: open \"$APP\"  （或在 Finder 双击）"
