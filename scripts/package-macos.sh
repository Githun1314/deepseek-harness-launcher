#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="${0:A:h}"
PROJECT_DIR="${SCRIPT_DIR:h}"
WORKSPACE_DIR="${PROJECT_DIR:h}"
OUTPUT_DIR="${WORKSPACE_DIR}/outputs"
LICENSE_DIR="${PROJECT_DIR}/Licenses"
RUNTIME_APP="${PROJECT_DIR}/runtime/app"
NODE_BINARY="${HARNESS_LAUNCHER_NODE_BINARY:-$(command -v node)}"
NPM_BINARY="${HARNESS_LAUNCHER_NPM_BINARY:-$(command -v npm)}"
VERSION="0.1.9"
ARCH="$(uname -m)"
ZIP_OUTPUT="${OUTPUT_DIR}/Harness-Launcher-v${VERSION}-macOS-${ARCH}.zip"
DMG_OUTPUT="${OUTPUT_DIR}/Harness-Launcher-v${VERSION}-macOS-${ARCH}.dmg"

if [[ ! -x "${NODE_BINARY}" ]]; then
  print -u2 "Node.js runtime not found: ${NODE_BINARY}"
  exit 1
fi
if [[ ! -x "${NPM_BINARY}" ]]; then
  print -u2 "npm not found: ${NPM_BINARY}"
  exit 1
fi
if [[ ! -f "${LICENSE_DIR}/DEEPSEEK-HARNESS-LICENSE.txt" || ! -f "${LICENSE_DIR}/DEEPSEEK-HARNESS-THIRD-PARTY-NOTICES.md" ]]; then
  print -u2 "Bundled DeepSeek Harness license files were not found at ${LICENSE_DIR}"
  exit 1
fi
if [[ -e "${ZIP_OUTPUT}" || -e "${DMG_OUTPUT}" ]]; then
  print -u2 "Output already exists. Move the existing v${VERSION} artifacts before packaging again."
  exit 1
fi

mkdir -p "${OUTPUT_DIR}"

print "Installing pinned Harness runtime…"
"${NPM_BINARY}" install --prefix "${RUNTIME_APP}" --omit=dev --no-audit --no-fund

print "Compiling native launcher…"
swift build --package-path "${PROJECT_DIR}" -c release

STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-launcher.XXXXXX")"
APP_BUNDLE="${STAGING_DIR}/Harness Launcher.app"
CONTENTS="${APP_BUNDLE}/Contents"
RESOURCES="${CONTENTS}/Resources"
DISK_ROOT="${STAGING_DIR}/Harness Launcher 内测版"
INSTALL_GUIDE="${PROJECT_DIR}/Packaging/InstallGuide.html"

cleanup() {
  if [[ -n "${STAGING_DIR:-}" && -d "${STAGING_DIR}" && "${STAGING_DIR}" == "${TMPDIR:-/tmp}"/harness-launcher.* ]]; then
    rm -rf "${STAGING_DIR}"
  fi
}
trap cleanup EXIT

mkdir -p "${CONTENTS}/MacOS" "${RESOURCES}/runtime/bin" "${RESOURCES}/runtime/app" "${RESOURCES}/licenses"
cp "${PROJECT_DIR}/.build/release/HarnessLauncher" "${CONTENTS}/MacOS/HarnessLauncher"
cp "${PROJECT_DIR}/App/Info.plist" "${CONTENTS}/Info.plist"
cp "${PROJECT_DIR}/Assets/AppIcon.icns" "${RESOURCES}/AppIcon.icns"
cp "${NODE_BINARY}" "${RESOURCES}/runtime/bin/node"
chmod 755 "${CONTENTS}/MacOS/HarnessLauncher" "${RESOURCES}/runtime/bin/node"
strip -S "${CONTENTS}/MacOS/HarnessLauncher"
ditto "${RUNTIME_APP}" "${RESOURCES}/runtime/app"
cp "${LICENSE_DIR}/DEEPSEEK-HARNESS-LICENSE.txt" "${RESOURCES}/licenses/DEEPSEEK-HARNESS-LICENSE.txt"
cp "${LICENSE_DIR}/DEEPSEEK-HARNESS-THIRD-PARTY-NOTICES.md" "${RESOURCES}/licenses/DEEPSEEK-HARNESS-THIRD-PARTY-NOTICES.md"
cp "${PROJECT_DIR}/THIRD_PARTY.md" "${RESOURCES}/licenses/LAUNCHER-THIRD-PARTY.md"

print "Preparing internal-test signature…"
xattr -cr "${APP_BUNDLE}"
codesign --force --deep --sign - "${APP_BUNDLE}"
codesign --verify --deep --strict "${APP_BUNDLE}"

print "Adding beginner installation guide…"
if [[ ! -f "${INSTALL_GUIDE}" ]]; then
  print -u2 "Installation guide not found: ${INSTALL_GUIDE}"
  exit 1
fi
mkdir -p "${DISK_ROOT}"
ditto "${APP_BUNDLE}" "${DISK_ROOT}/Harness Launcher.app"
cp "${INSTALL_GUIDE}" "${DISK_ROOT}/【先看这里】安装说明.html"
ln -s /Applications "${DISK_ROOT}/Applications"

print "Creating internal-test files…"
ditto -c -k --sequesterRsrc --keepParent "${DISK_ROOT}" "${ZIP_OUTPUT}"
hdiutil create -volname "Harness Launcher 内测版" -srcfolder "${DISK_ROOT}" -ov -format UDZO "${DMG_OUTPUT}" >/dev/null

print "Created:"
print "  ${ZIP_OUTPUT}"
print "  ${DMG_OUTPUT}"
