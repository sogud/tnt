#!/bin/bash
# scripts/release.sh - TNT 自动打包发布
#
# 使用:
#   ./scripts/release.sh              # 构建本地 DMG
#   ./scripts/release.sh --upload     # 构建并上传到 GitHub Release
#   ./scripts/release.sh --notarize   # Apple notarization (需要 Developer 账号)
#   ./scripts/release.sh --upload --notarize
#
# 版本号来源:
#   1. --version <VERSION> 手动指定
#   2. git tag (v1.0.0 -> 1.0.0)
#   3. 默认: 1.0.0-dev

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="$PROJECT_ROOT/.build/release"
APP_NAME="TNT"
APP_BUNDLE="$PROJECT_ROOT/$APP_NAME.app"
APP_ICON_SOURCE="$PROJECT_ROOT/assets/tnt.png"
DMG_NAME="$APP_NAME-VERSION.dmg"

# 默认值
VERSION=""
UPLOAD=false
NOTARIZE=false

# 解析参数
while [[ $# -gt 0 ]]; do
    case $1 in
        --version)
            VERSION="$2"
            shift 2
            ;;
        --upload)
            UPLOAD=true
            shift
            ;;
        --notarize)
            NOTARIZE=true
            shift
            ;;
        --help|-h)
            echo "使用: $0 [--version <VERSION>] [--upload] [--notarize]"
            echo ""
            echo "选项:"
            echo "  --version   指定版本号 (默认: git tag 或 1.0.0-dev)"
            echo "  --upload    上传到 GitHub Release"
            echo "  --notarize  Apple notarization (需要 Developer 账号)"
            exit 0
            ;;
        *)
            echo "未知参数: $1"
            exit 1
            ;;
    esac
done

# 确定版本号
if [[ -z "$VERSION" ]]; then
    TAG=$(git describe --tags --exact-match 2>/dev/null || git describe --tags 2>/dev/null || echo "")
    if [[ -n "$TAG" ]]; then
        # v1.0.0 -> 1.0.0
        VERSION="${TAG#v}"
    else
        VERSION="1.0.0-dev"
    fi
fi

echo "=== TNT Release Script ==="
echo "Version: $VERSION"
echo "Upload: $UPLOAD"
echo "Notarize: $NOTARIZE"
echo ""

# Step 1: Build release
echo "[1/5] Building release..."
cd "$PROJECT_ROOT"
swift build -c release --disable-sandbox

# Step 2: Create .app bundle
echo "[2/5] Creating .app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# 复制可执行文件
cp "$BUILD_DIR/tnt-app" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# 生成 App 图标
if [[ -f "$APP_ICON_SOURCE" ]]; then
    ICONSET="$APP_BUNDLE/Contents/Resources/TNT.iconset"
    mkdir -p "$ICONSET"
    sips -z 16 16 "$APP_ICON_SOURCE" --out "$ICONSET/icon_16x16.png" >/dev/null
    sips -z 32 32 "$APP_ICON_SOURCE" --out "$ICONSET/icon_16x16@2x.png" >/dev/null
    sips -z 32 32 "$APP_ICON_SOURCE" --out "$ICONSET/icon_32x32.png" >/dev/null
    sips -z 64 64 "$APP_ICON_SOURCE" --out "$ICONSET/icon_32x32@2x.png" >/dev/null
    sips -z 128 128 "$APP_ICON_SOURCE" --out "$ICONSET/icon_128x128.png" >/dev/null
    sips -z 256 256 "$APP_ICON_SOURCE" --out "$ICONSET/icon_128x128@2x.png" >/dev/null
    sips -z 256 256 "$APP_ICON_SOURCE" --out "$ICONSET/icon_256x256.png" >/dev/null
    sips -z 512 512 "$APP_ICON_SOURCE" --out "$ICONSET/icon_256x256@2x.png" >/dev/null
    sips -z 512 512 "$APP_ICON_SOURCE" --out "$ICONSET/icon_512x512.png" >/dev/null
    sips -z 1024 1024 "$APP_ICON_SOURCE" --out "$ICONSET/icon_512x512@2x.png" >/dev/null
    iconutil -c icns "$ICONSET" -o "$APP_BUNDLE/Contents/Resources/TNT.icns"
    rm -rf "$ICONSET"
fi

# 创建 Info.plist
cat > "$APP_BUNDLE/Contents/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>Thinking Native Terminal</string>
    <key>CFBundleIdentifier</key>
    <string>com.sogud.tnt</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>TNT</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright 2026 sogud</string>
</dict>
</plist>
EOF

# Step 3: Create DMG
echo "[3/5] Creating DMG..."
DMG_PATH="$PROJECT_ROOT/${APP_NAME}-${VERSION}.dmg"
rm -f "$DMG_PATH"
hdiutil create -volname "$APP_NAME" -srcfolder "$APP_BUNDLE" -ov -format UDZO "$DMG_PATH"

# Step 4: Notarization (可选)
if [[ "$NOTARIZE" == "true" ]]; then
    echo "[4/5] Notarizing..."
    
    # 检查环境
    if ! command -v notarytool &> /dev/null; then
        echo "错误: notarytool 未找到，需要 Xcode"
        exit 1
    fi
    
    # 需要 Apple ID 和 Team ID
    APPLE_ID="${APPLE_ID:-}"
    TEAM_ID="${TEAM_ID:-}"
    PASSWORD="${APPLE_DEVELOPER_PASSWORD:-}"
    
    if [[ -z "$APPLE_ID" || -z "$TEAM_ID" || -z "$PASSWORD" ]]; then
        echo "错误: 需要设置 APPLE_ID, TEAM_ID, APPLE_DEVELOPER_PASSWORD 环境变量"
        echo "或使用: xcrun notarytool store-credentials"
        exit 1
    fi
    
    # 提交 notarization
    SUBMIT_OUTPUT=$(xcrun notarytool submit "$DMG_PATH" \
        --apple-id "$APPLE_ID" \
        --team-id "$TEAM_ID" \
        --password "$PASSWORD" \
        --wait 2>&1)
    
    echo "$SUBMIT_OUTPUT"
    
    if echo "$SUBMIT_OUTPUT" | grep -q "status: Accepted"; then
        echo "Notarization 成功"
        xcrun stapler staple "$DMG_PATH"
        echo "Stapling 完成"
    else
        echo "Notarization 失败"
        exit 1
    fi
else
    echo "[4/5] Skipping notarization (--notarize 未启用)"
fi

# Step 5: Upload to GitHub (可选)
if [[ "$UPLOAD" == "true" ]]; then
    echo "[5/5] Uploading to GitHub Release..."
    
    # 检查是否有对应 tag
    TAG="v$VERSION"
    if ! git rev-parse "$TAG" 2>/dev/null; then
        echo "创建 tag $TAG..."
        git tag "$TAG"
        git push origin "$TAG"
    fi
    
    # 创建或更新 release
    gh release create "$TAG" "$DMG_PATH" \
        --title "TNT $VERSION" \
        --notes "Thinking Native Terminal - macOS native terminal + ACP agent host

## 功能
- Swift + AppKit 原生终端
- libghostty core via TNTGhosttyBridge; libghostty-vt VT/state layer
- Cmd+K AI Mode
- ACP Agent Host (Codex CLI 等)
- posix_spawn PTY
- CoreText renderer

## 安装
双击 DMG，拖拽到 Applications

## 系统要求
macOS 14.0+" \
        --repo sogud/tnt
    
    echo "上传完成: https://github.com/sogud/tnt/releases/tag/$TAG"
else
    echo "[5/5] Skipping upload (--upload 未启用)"
fi

echo ""
echo "=== 完成 ==="
echo "App: $APP_BUNDLE"
echo "DMG: $DMG_PATH"
echo "Size: $(du -h "$DMG_PATH" | cut -f1)"
