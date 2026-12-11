#!/usr/bin/env bash
set -euo pipefail

SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
if [ -d "$SDK_PATH" ] && [ ! -d "/Applications/Xcode.app" ]; then
  export SDKROOT="$SDK_PATH"
fi

cd "$(dirname "$0")"
exec swift run ExoticApp "$@"
