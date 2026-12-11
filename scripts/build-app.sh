#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="MinimalNotch"
EXECUTABLE_NAME="MinimalNotchApp"
BUNDLE_ID="com.minimalnotch.app"
VERSION="0.1.0"

DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
INSTALL_PATH="/Applications/${APP_NAME}.app"

INSTALL=false
for arg in "$@"; do
  case "$arg" in
    --install)
      INSTALL=true
      ;;
    -h|--help)
      echo "Usage: $0 [--install]"
      echo "  --install  ビルド後に起動中アプリを終了し、${INSTALL_PATH} へ上書き＆再起動する"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

cd "${ROOT_DIR}"

echo "Building ${EXECUTABLE_NAME} (release)..."
swift build -c release ${SWIFT_BUILD_FLAGS:-}
BIN_DIR="$(swift build -c release --show-bin-path ${SWIFT_BUILD_FLAGS:-})"
BIN_PATH="${BIN_DIR}/${EXECUTABLE_NAME}"

if [[ ! -f "${BIN_PATH}" ]]; then
  echo "Error: ビルド済みバイナリが見つかりません: ${BIN_PATH}" >&2
  exit 1
fi

echo "Assembling ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Resources"
cp "${BIN_PATH}" "${APP_BUNDLE}/Contents/MacOS/${EXECUTABLE_NAME}"
chmod +x "${APP_BUNDLE}/Contents/MacOS/${EXECUTABLE_NAME}"

cat > "${APP_BUNDLE}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleExecutable</key>
    <string>${EXECUTABLE_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSScreenCaptureUsageDescription</key>
    <string>テーマ切り替え時に画面全体のスムーズな円形リビールアニメーションを描画するために使用します。</string>
</dict>
</plist>
EOF

echo "Signing ${APP_BUNDLE} (ad-hoc)..."
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "Created: ${APP_BUNDLE}"

if [[ "${INSTALL}" == "true" ]]; then
  if pgrep -x "${EXECUTABLE_NAME}" >/dev/null 2>&1; then
    echo "Stopping running ${APP_NAME}..."
    pkill -x "${EXECUTABLE_NAME}" || true
    for _ in $(seq 1 20); do
      pgrep -x "${EXECUTABLE_NAME}" >/dev/null 2>&1 || break
      sleep 0.1
    done
  fi

  echo "Installing to ${INSTALL_PATH}..."
  rm -rf "${INSTALL_PATH}"
  cp -R "${APP_BUNDLE}" "${INSTALL_PATH}"
  echo "Launching ${INSTALL_PATH}..."
  open "${INSTALL_PATH}"
  echo "Installed and launched: ${INSTALL_PATH}"
fi
