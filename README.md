# iPod video for iPhone

Runs Apple's original iPod video (5th generation) software on an iPhone, with a
touch click wheel.

<img src="docs/screenshot.png" width="460" alt="The iPod main menu and the game Brick running in the app">

This repository and the app contain **no Apple software**. On first launch the app
downloads iPod software 1.3 from Apple's own server, or you choose the file
`iPod_13.1.3.ipsw` yourself.

## Install

You need an iPhone or iPad with iOS 16 or later. The app is not in the App Store,
so it has to be signed with your own Apple account. With a free account it stops
opening after 7 days and has to be installed again.

### With a sideloading app

1. Download `iPodVideo.ipa` from the [latest release](../../releases/latest).
2. Install it with a tool that signs apps with your Apple account, for example
   [AltStore](https://altstore.io) or [Sideloadly](https://sideloadly.io).
3. Open the app and tap **Download from Apple**.

### With Xcode on a Mac

1. Clone this repository and run `scripts/get-core.sh`. It downloads the compiled
   emulator from the release.
2. Open `App/iPodVideo.xcodeproj`. In **Signing & Capabilities**, choose your team
   and change the bundle identifier to one of your own.
3. Connect the iPhone, choose it at the top of the window and press Run.

The iPhone may ask you to turn on Developer Mode in **Settings > Privacy &
Security**, and to trust your account in **Settings > General > VPN & Device
Management**.

## Controls

| Touch | iPod |
|---|---|
| Slide around the ring | click wheel |
| Tap or hold the ring at a symbol | Menu, next, previous, Play/Pause |
| Tap the centre | Select |

Brick is in **Extras > Games**.

## What works

| | |
|---|---|
| Menus, click wheel, Brick | work |
| Sound | none, the emulator has no sound hardware for this iPod |
| Music, photos, videos | the iPod is empty, and there is no way to add files |
| Settings | reset when the app is closed |

An earlier build ran on an iPhone 16 Pro with iOS 27.3. The setup screen has been
tested in the iOS 27 simulator only, and installing the `.ipa` with a sideloading
tool has not been tested. Other devices and iOS versions are untested too.

## How it works

The app runs [QEMU](https://www.qemu.org) with the iPod video machine of the
[RepriseOS emulator](https://github.com/RepriseOS/emulator). iOS does not let apps
generate code, so QEMU uses its interpreter. [Building the core](docs/BUILDING.md)
describes the changes and the build.

## Credits

- [David Montero Crespo](https://github.com/davidmonterocrespo24/qemu-ipod-classic)
  created the iPod video machine, [RepriseOS](https://github.com/RepriseOS/emulator)
  develops it further.
- [QEMU](https://www.qemu.org), [Rockbox](https://www.rockbox.org) and iPodLinux made
  that possible.
- The iPhone port was written with [Claude Code](https://claude.com/claude-code).

## Licence

GPL-2.0-or-later for the files in this repository. The app as a whole is GPL-2.0,
like QEMU, see [LICENSE](LICENSE). It also contains GLib (LGPL-2.1-or-later),
libffi (MIT), PCRE2 (BSD) and pixman (MIT). Each release has an archive with the
source of all of them.

Not affiliated with Apple Inc. iPod and iPhone are trademarks of Apple Inc.
