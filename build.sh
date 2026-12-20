#!/bin/zsh
set -euo pipefail

APP_NAME="ApkRun"
BUILD_DIR="build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

swiftc -O -module-cache-path /tmp/swift-module-cache -framework Cocoa Sources/main.swift -o "${MACOS_DIR}/${APP_NAME}"
cp Info.plist "${CONTENTS_DIR}/Info.plist"
cp Assets/AppIcon.png "${RESOURCES_DIR}/AppIcon.png"

# Ad-hoc sign so macOS Gatekeeper/LaunchServices accepts the bundle locally
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "Built ${APP_BUNDLE} successfully."
