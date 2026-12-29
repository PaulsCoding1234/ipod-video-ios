#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Build libipodcore.dylib: build-core.sh <emulator source> <deps workdir> iphoneos|iphonesimulator
set -e
src=$1; deps=$2/out-$3; k=$3
sdk=$(xcrun --sdk $k --show-sdk-path)
target=arm64-apple-ios16.0; [ $k = iphonesimulator ] && target=$target-simulator
export PKG_CONFIG_LIBDIR="$deps/lib/pkgconfig" PKG_CONFIG_PATH=
rm -rf "$src/build-$k"; mkdir "$src/build-$k"; cd "$src/build-$k"
../configure --python="$src/.venv/bin/python" --cross-prefix= --cpu=aarch64 \
    --cc="clang -target $target -isysroot $sdk" --host-cc=clang \
    --cxx="clang++ -target $target -isysroot $sdk" \
    --objcc="clang -target $target -isysroot $sdk" \
    --extra-cflags="-I$deps/include" \
    --target-list=arm-softmmu --without-default-features --without-default-devices \
    --with-devices-arm=ipodvideo --enable-system --enable-tcg-interpreter \
    --enable-pixman --disable-werror --disable-docs --disable-tools \
    > configure.log 2>&1 || { tail -20 configure.log; exit 1; }
ninja -k 0 -j${JOBS:-4} libipodcore.dylib > ninja.log 2>&1 || { grep -A8 'error:\|Undefined' ninja.log | head -60; exit 1; }
echo "$k: $(ls -l libipodcore.dylib | awk '{print $5}') bytes"
