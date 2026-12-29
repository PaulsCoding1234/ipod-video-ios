#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Wrap both dylibs as App/ipodcore.xcframework: package-core.sh <emulator source>
set -e
src=$1; cd "$(dirname "$0")/../App"; tmp=$(mktemp -d)
rm -rf ipodcore.xcframework
args=()
for k in iphoneos iphonesimulator; do
  f=$tmp/$k/ipodcore.framework; mkdir -p $f/Headers
  cp "$src/include/ipodcore.h" $f/Headers/
  strip -x -o $f/ipodcore "$src/build-$k/libipodcore.dylib" 2>/dev/null
  install_name_tool -id @rpath/ipodcore.framework/ipodcore $f/ipodcore 2>/dev/null
  p=iPhoneOS; [ $k = iphonesimulator ] && p=iPhoneSimulator
  plutil -create xml1 $f/Info.plist
  for kv in CFBundleExecutable=ipodcore CFBundleIdentifier=org.ipodvideo.core CFBundleName=ipodcore \
            CFBundlePackageType=FMWK CFBundleShortVersionString=1.0 CFBundleVersion=1 MinimumOSVersion=16.0; do
    plutil -insert ${kv%%=*} -string "${kv#*=}" $f/Info.plist
  done
  plutil -insert CFBundleSupportedPlatforms -json "[\"$p\"]" $f/Info.plist
  codesign -f -s - $f 2>/dev/null
  args+=(-framework $f)
done
xcodebuild -create-xcframework "${args[@]}" -output ipodcore.xcframework | tail -1
rm -rf "$tmp"
