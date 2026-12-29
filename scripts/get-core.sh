#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Download the compiled emulator from the release into App/.
set -e
cd "$(dirname "$0")/../App"
sha=49701240a299b34d0ea0f2974709948725d7a46527b95158b4e39a18252b8d5d
zip=$(mktemp)
trap 'rm -f "$zip"' EXIT
curl -fL -o "$zip" https://github.com/PaulsCoding1234/ipod-video-ios/releases/download/v1.0/ipodcore.xcframework.zip
echo "$sha  $zip" | shasum -a 256 -c - >/dev/null
rm -rf ipodcore.xcframework
unzip -q "$zip"
echo "ipodcore.xcframework is ready"
