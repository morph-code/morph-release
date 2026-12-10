#!/bin/sh
# Morph `morph-computerd` 无 UI 服务器一键安装脚本（纯 POSIX sh，零 bash/jq/python 依赖）。
#
# 用法:
#   curl -fsSL https://raw.githubusercontent.com/morph-code/morph-release/main/install-computerd.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/morph-code/morph-release/main/install-computerd.sh | sh -s -- --channel beta
#   curl -fsSL https://raw.githubusercontent.com/morph-code/morph-release/main/install-computerd.sh | sh -s -- --version 0.1.0-beta.8 --dir /usr/local/bin
#
# 环境变量覆写:
#   MORPH_CHANNEL          发布通道（beta | stable，默认 beta）
#   MORPH_VERSION          显式版本号（如 0.1.0-beta.8 或 v0.1.0-beta.8；设置后直连该版本 Release 产物与 SHA256SUMS）
#   MORPH_INSTALL_DIR      安装目录（默认 root 为 /usr/local/bin，非 root 为 ~/.local/bin）
#   MORPH_RELEASE_REPO     GitHub Release 仓库（默认 morph-code/morph-release）
#   MORPH_RAW_BASE_URL     可选清单原始基址覆写（默认 https://raw.githubusercontent.com/<repo>/main）
#   MORPH_RELEASE_BASE_URL 可选 Release 下载基址覆写（默认 https://github.com/<repo>/releases/download）
#
# [PROTOCOL]: 变更时更新此头部，然后检查 AGENTS.md
set -eu

CHANNEL="${MORPH_CHANNEL:-beta}"
VERSION="${MORPH_VERSION:-}"
INSTALL_DIR="${MORPH_INSTALL_DIR:-}"
RELEASE_REPO="${MORPH_RELEASE_REPO:-morph-code/morph-release}"
RAW_BASE_URL="${MORPH_RAW_BASE_URL:-}"
RELEASE_BASE_URL="${MORPH_RELEASE_BASE_URL:-}"
OVERRIDE_OS="${MORPH_INSTALL_OS:-}"
OVERRIDE_ARCH="${MORPH_INSTALL_ARCH:-}"

usage() {
  cat <<'EOF'
Install standalone morph-computerd for headless Linux or macOS servers.

Usage:
  install-computerd.sh [options]

Options:
  --channel <beta|stable>   Release channel to install from (default: beta)
  --version <ver>           Install an explicit version (e.g. 0.1.0-beta.8 or v0.1.0-beta.8)
  --dir <path>              Target bin directory (default: /usr/local/bin for root, ~/.local/bin otherwise)
  --repo <owner/repo>       GitHub release repository (default: morph-code/morph-release)
  -h, --help                Show this help message
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --channel)
      [ "$#" -ge 2 ] || { echo "ERROR: --channel requires a value" >&2; exit 2; }
      CHANNEL="$2"
      shift 2
      ;;
    --version)
      [ "$#" -ge 2 ] || { echo "ERROR: --version requires a value" >&2; exit 2; }
      VERSION="$2"
      shift 2
      ;;
    --dir)
      [ "$#" -ge 2 ] || { echo "ERROR: --dir requires a value" >&2; exit 2; }
      INSTALL_DIR="$2"
      shift 2
      ;;
    --repo)
      [ "$#" -ge 2 ] || { echo "ERROR: --repo requires a value" >&2; exit 2; }
      RELEASE_REPO="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "ERROR: unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

case "$CHANNEL" in
  beta|stable) ;;
  *)
    echo "ERROR: unsupported --channel '${CHANNEL}'; expected 'beta' or 'stable'" >&2
    exit 2
    ;;
esac

if [ -z "$RAW_BASE_URL" ]; then
  RAW_BASE_URL="https://raw.githubusercontent.com/${RELEASE_REPO}/main"
fi
if [ -z "$RELEASE_BASE_URL" ]; then
  RELEASE_BASE_URL="https://github.com/${RELEASE_REPO}/releases/download"
fi

if [ -z "$INSTALL_DIR" ]; then
  if [ "$(id -u)" -eq 0 ]; then
    INSTALL_DIR="/usr/local/bin"
  else
    INSTALL_DIR="${HOME}/.local/bin"
  fi
fi

RAW_OS="${OVERRIDE_OS:-$(uname -s)}"
RAW_ARCH="${OVERRIDE_ARCH:-$(uname -m)}"

case "$RAW_OS" in
  Linux|linux) OS="linux" ;;
  Darwin|darwin|macos) OS="macos" ;;
  *)
    echo "ERROR: unsupported operating system '${RAW_OS}' (supported: Linux, macOS)" >&2
    exit 1
    ;;
esac

case "$RAW_ARCH" in
  x86_64|amd64) ARCH="x86_64" ;;
  aarch64|arm64) ARCH="aarch64" ;;
  *)
    echo "ERROR: unsupported CPU architecture '${RAW_ARCH}' (supported: x86_64, aarch64/arm64)" >&2
    exit 1
    ;;
esac

PLATFORM="${OS}-${ARCH}"
case "$PLATFORM" in
  linux-x86_64|linux-aarch64|macos-aarch64) ;;
  *)
    echo "ERROR: no prebuilt morph-computerd release for '${PLATFORM}' (supported: linux-x86_64, linux-aarch64, macos-aarch64)" >&2
    exit 1
    ;;
esac

fetch_file() {
  url="$1"
  out="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 3 --retry-delay 1 "$url" -o "$out"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$out" "$url"
  else
    echo "ERROR: neither curl nor wget is available on PATH" >&2
    exit 1
  fi
}

sha256_file() {
  target="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$target" | awk '{print tolower($1)}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$target" | awk '{print tolower($1)}'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "$target" | awk '{print tolower($NF)}'
  else
    echo "ERROR: no SHA-256 verifier found (need sha256sum, shasum, or openssl)" >&2
    exit 1
  fi
}

extract_manifest_field() {
  manifest="$1"
  platform="$2"
  field="$3"
  awk -v plat="$platform" -v key="$field" '
    BEGIN { in_plat = 0 }
    index($0, "\"" plat "\"") > 0 && index($0, "{") > 0 { in_plat = 1; next }
    in_plat == 1 && index($0, "}") > 0 { in_plat = 0; next }
    in_plat == 1 && index($0, "\"" key "\"") > 0 {
      line = $0
      sub("^.*\"" key "\"[[:space:]]*:[[:space:]]*\"", "", line)
      sub("\".*$", "", line)
      print line
      exit 0
    }
  ' "$manifest"
}

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT INT TERM

if [ -n "$VERSION" ]; then
  CLEAN_VERSION="${VERSION#v}"
  TAG="v${CLEAN_VERSION}"
  TARBALL_NAME="morph-computerd-${CLEAN_VERSION}-${PLATFORM}.tar.gz"
  DOWNLOAD_URL="${RELEASE_BASE_URL}/${TAG}/${TARBALL_NAME}"
  SUMS_URL="${RELEASE_BASE_URL}/${TAG}/morph-computerd-${CLEAN_VERSION}-SHA256SUMS.txt"
  SUMS_FILE="${TMP_DIR}/SHA256SUMS.txt"
  echo "==> Fetching checksums for morph-computerd ${TAG} (${PLATFORM})..."
  fetch_file "$SUMS_URL" "$SUMS_FILE"
  EXPECTED_SHA="$(awk -v name="$TARBALL_NAME" '$2 == name || $2 == ("*" name) { print tolower($1); exit 0 }' "$SUMS_FILE")"
  if [ -z "$EXPECTED_SHA" ]; then
    echo "ERROR: checksum entry for ${TARBALL_NAME} not found in ${SUMS_URL}" >&2
    exit 1
  fi
else
  MANIFEST_URL="${RAW_BASE_URL}/channels/${CHANNEL}/computerd.json"
  MANIFEST_FILE="${TMP_DIR}/computerd.json"
  echo "==> Resolving latest morph-computerd (${CHANNEL}, ${PLATFORM})..."
  fetch_file "$MANIFEST_URL" "$MANIFEST_FILE"
  DOWNLOAD_URL="$(extract_manifest_field "$MANIFEST_FILE" "$PLATFORM" "url")"
  EXPECTED_SHA="$(extract_manifest_field "$MANIFEST_FILE" "$PLATFORM" "sha256" | tr 'A-F' 'a-f')"
  if [ -z "$DOWNLOAD_URL" ] || [ -z "$EXPECTED_SHA" ]; then
    echo "ERROR: platform '${PLATFORM}' not found in ${MANIFEST_URL}" >&2
    exit 1
  fi
fi

ARCHIVE_PATH="${TMP_DIR}/morph-computerd.tar.gz"
echo "==> Downloading ${DOWNLOAD_URL}..."
fetch_file "$DOWNLOAD_URL" "$ARCHIVE_PATH"

ACTUAL_SHA="$(sha256_file "$ARCHIVE_PATH")"
if [ "$ACTUAL_SHA" != "$EXPECTED_SHA" ]; then
  echo "ERROR: SHA-256 mismatch for downloaded archive!" >&2
  echo "  expected: ${EXPECTED_SHA}" >&2
  echo "  actual:   ${ACTUAL_SHA}" >&2
  exit 1
fi
echo "==> Verified SHA-256: ${ACTUAL_SHA}"

EXTRACT_DIR="${TMP_DIR}/extract"
mkdir -p "$EXTRACT_DIR"
tar -xzf "$ARCHIVE_PATH" -C "$EXTRACT_DIR"
if [ ! -f "${EXTRACT_DIR}/morph-computerd" ]; then
  echo "ERROR: downloaded archive does not contain morph-computerd executable" >&2
  exit 1
fi
chmod 0755 "${EXTRACT_DIR}/morph-computerd"

mkdir -p "$INSTALL_DIR"
STAGED_BIN="${INSTALL_DIR}/.morph-computerd.tmp.$$"
cp -f "${EXTRACT_DIR}/morph-computerd" "$STAGED_BIN"
chmod 0755 "$STAGED_BIN"
mv -f "$STAGED_BIN" "${INSTALL_DIR}/morph-computerd"

INSTALLED_VERSION="$("${INSTALL_DIR}/morph-computerd" --version 2>&1 || true)"
echo "==> Installed ${INSTALLED_VERSION:-morph-computerd} to ${INSTALL_DIR}/morph-computerd"

case ":${PATH:-}:" in
  *":${INSTALL_DIR}:"*) ;;
  *)
    echo ""
    echo "NOTE: ${INSTALL_DIR} is not currently on your PATH. Add it with:"
    echo "  export PATH=\"${INSTALL_DIR}:\$PATH\""
    ;;
esac

echo ""
SYSTEM_SERVICE_JSON="${MORPH_SYSTEM_SERVICE_JSON:-/var/lib/morph-computerd/service.json}"
if [ -f "${HOME:-}/.morph/computerd/service.json" ] || [ -f "${SYSTEM_SERVICE_JSON}" ]; then
  echo "Existing service detected; run 'morph-computerd service restart' to apply the updated binary."
else
  echo "Run 'morph-computerd service install --help' to register as a background service."
fi
