#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
INSTALL_DIR="${1:-$HOME/.local/bin}"

SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
if [ -d "$SDK_PATH" ] && [ ! -d "/Applications/Xcode.app" ]; then
  export SDKROOT="$SDK_PATH"
fi

echo "==> Building exotic CLI (release arm64)..."
swift build -c release --product exotic --package-path "$ROOT_DIR"

mkdir -p "$INSTALL_DIR"
cp "$ROOT_DIR/.build/release/exotic" "$INSTALL_DIR/exotic"
chmod +x "$INSTALL_DIR/exotic"

echo "==> Installed: $INSTALL_DIR/exotic"
echo "Run: $INSTALL_DIR/exotic status"
