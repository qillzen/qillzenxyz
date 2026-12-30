#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
app="$work/Payload/Qilzen.app"
mkdir -p "$app"
xcrun --sdk iphoneos swiftc -parse-as-library -swift-version 5 -O -target arm64-apple-ios16.0 -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" App.swift Gate.swift -o "$app/Qilzen"
test -x "$app/Qilzen"
xcrun lipo -verify_arch arm64 "$app/Qilzen"
cp Info.plist "$app/"
plutil -lint "$app/Info.plist"
out="$PWD/QILZEN-Key-unsigned.ipa"
(cd "$work" && zip -qr Qilzen.zip Payload)
mv "$work/Qilzen.zip" "$out"
unzip -t "$out"
shasum -a 256 "$out"
