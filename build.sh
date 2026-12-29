#!/bin/bash
set -eu
cd "$(dirname "$0")"
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/padpilot-modules"
app="${OUTPUT_APP:-PadPilot.app}/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
swiftc -sdk "${SDKROOT:-/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk}" -target arm64-apple-macos14.0 -swift-version 5 -O -parse-as-library Sources/*.swift -o "$app/MacOS/PadPilot"
cp Info.plist "$app/"
codesign --force --sign - "${app%/Contents}"
