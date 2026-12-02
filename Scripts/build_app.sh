#!/usr/bin/env bash
# 不依赖 Xcode 工程的快速打包脚本（需要 macOS Command Line Tools）
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/build/ImageViewer.app"
BIN="$APP/Contents/MacOS/ImageViewer"

mkdir -p "$APP/Contents/MacOS"

# 收集所有 Swift 源文件
mapfile -t SOURCES < <(find "$ROOT/Sources" -name '*.swift' -type f | sort)
if [ ${#SOURCES[@]} -eq 0 ]; then
  echo "未找到 Swift 源文件" >&2
  exit 1
fi

echo "编译 ${#SOURCES[@]} 个 Swift 文件..."
swiftc -parse-as-library -O "${SOURCES[@]}" -o "$BIN"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>ImageViewer</string>
    <key>CFBundleDisplayName</key><string>ImageViewer</string>
    <key>CFBundleIdentifier</key><string>com.small32.ImageViewer</string>
    <key>CFBundleExecutable</key><string>ImageViewer</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>12.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

echo "已生成：$APP"
