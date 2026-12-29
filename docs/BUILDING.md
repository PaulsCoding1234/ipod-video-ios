# Building the core

`ipodcore.xcframework` is QEMU as a library, for iPhone and simulator. You only need
to build it to change the emulator. Otherwise `scripts/get-core.sh` downloads it.

## Build

You need a Mac with Apple silicon, Xcode, and `ninja`, `pkgconf` and `python@3.13`
from Homebrew. No folder may have a space in its path.

1. Get the emulator:

   ```sh
   git clone https://github.com/RepriseOS/emulator ~/ipod/emulator
   cd ~/ipod/emulator
   git checkout 2237f355f578b1536d8a4b4dd565a4b20f25d264
   git apply /path/to/ipod-video-ios/scripts/emulator-ios.patch
   python3.13 -m venv .venv && .venv/bin/pip install distlib
   ```

2. Unpack [GLib 2.84.4](https://download.gnome.org/sources/glib/2.84/) and
   [pixman 0.46.4](https://www.cairographics.org/releases/) in `~/ipod/deps`, then:

   ```sh
   cd ~/ipod/deps
   python3.13 -m venv venv && venv/bin/pip install meson packaging
   cd glib-2.84.4 && ../venv/bin/meson subprojects download libffi pcre2 proxy-libintl gvdb
   ```

3. In `scripts/`, for `iphoneos` and again for `iphonesimulator`:

   ```sh
   ./build-deps.sh ~/ipod/deps iphoneos
   ./build-core.sh ~/ipod/emulator ~/ipod/deps iphoneos
   ```

4. Run `./package-core.sh ~/ipod/emulator`.

The source archive of a release holds the patched emulator, GLib and pixman, with
the subprojects they need.

## Changes to the emulator

| File | Change |
|---|---|
| `ui/ipodcore.c`, `include/ipodcore.h` | what the app calls: start, screen, buttons, wheel, pause |
| `hw/arm/ipod_video/ipod_video.c` | wheel position and buttons from touch, naps for the idle second processor |
| `tcg/region.c` | no `MAP_JIT` with the interpreter, a real iPhone refuses it |
| `meson.build` | builds a library on iOS |
| `block/file-posix.c` | a header that is missing on iOS |
| `configs/devices/arm-softmmu/ipodvideo.mak` | builds only the iPod video |

The iPod's second processor polls a lock while it has nothing to do, which kept one
core of the iPhone busy. It now naps for 9 ms at a time while it does that. In the
simulator the idle load went from about 104% to about 32% of one core.

## Firmware

`App/Sources/Firmware.swift` accepts only `iPod_13.1.3.ipsw` and checks its SHA-256.
Apple serves the file over HTTP only, so `Info.plist` allows HTTP for
`appldnld.apple.com`. The app writes two files to its own storage: the operating
system, and a disk with Apple's firmware partition and an empty FAT32 volume. QEMU
runs with `-snapshot`, so the disk never changes.
