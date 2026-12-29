#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Cross-compile GLib (with libffi, pcre2, libintl) and pixman as static
# libraries for one platform: build-deps.sh <workdir> iphoneos|iphonesimulator
# <workdir> holds the unpacked glib-2.84.4 and pixman-0.46.4, a venv with meson
# and must have no spaces in its path.
set -e
cd "$1"; k=$2; export PATH="$PWD/venv/bin:$PATH"
sdk=$(xcrun --sdk $k --show-sdk-path); t=arm64-apple-ios16.0; sub=ios
[ $k = iphonesimulator ] && { t=$t-simulator; sub=ios-simulator; }
cat > $k.ini <<INI
[binaries]
c = ['clang','-target','$t','-isysroot','$sdk']
cpp = ['clang++','-target','$t','-isysroot','$sdk']
objc = ['clang','-target','$t','-isysroot','$sdk']
objcpp = ['clang++','-target','$t','-isysroot','$sdk']
ar = 'ar'
ranlib = 'ranlib'
strip = 'strip'
pkg-config = 'pkg-config'
[properties]
needs_exe_wrapper = true
pkg_config_libdir = '$PWD/out-$k/lib/pkgconfig'
[host_machine]
system = 'darwin'
subsystem = '$sub'
kernel = 'xnu'
cpu_family = 'aarch64'
cpu = 'aarch64'
endian = 'little'
INI
A=(--cross-file $k.ini --prefix "$PWD/out-$k" --libdir lib --default-library static --buildtype release)
rm -rf b-glib-$k b-pix-$k
{ meson setup b-glib-$k glib-2.84.4 "${A[@]}" -Dtests=false -Dnls=disabled \
    -Dintrospection=disabled -Dglib_debug=disabled -Dxattr=false -Dlibmount=disabled \
    -Dman-pages=disabled -Ddocumentation=false -Dselinux=disabled -Dpcre2:jit=disabled \
    --force-fallback-for=libffi,libpcre2-8,intl
  ninja -j4 -C b-glib-$k install; } > glib-$k.log 2>&1 || { tail -15 glib-$k.log; exit 1; }
{ meson setup b-pix-$k pixman-0.46.4 "${A[@]}" -Dtests=disabled -Ddemos=disabled \
    -Dgtk=disabled -Dlibpng=disabled -Dopenmp=disabled
  ninja -j4 -C b-pix-$k install; } > pix-$k.log 2>&1 || { tail -15 pix-$k.log; exit 1; }
echo "$k done"
