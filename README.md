# jinsb

iOS 27.0 - 27.2.1.

<img src="docs/duo_home.jpg" width="320" alt="iPhone Duo home screen with Atria, NetHUD and 2nd">

![status cluster on the iPhone Duo](docs/duo_cluster.png)

![MilkyWay on the iPad](docs/milkyway_ipad.jpg)

![NetHUD on the iPad](docs/nethud_ipad_zoom.png)

## Tweaks included

| tweak | what it does |
|---|---|
| NetHUD | upload and download speed in the status bar |
| 2nd | date under the status bar clock |
| MilkyWay | apps in floating windows, opened by a long press in the app switcher |
| Atria | home screen layout; off by default |
| Dock5 | five icons in the dock; iPhone Duo only |
| DuoMirror | for the left hand: dock on the left edge, and Reachability; iPhone Duo only |
| Cylinder | page effects on the home screen |

## Tweaks in the built-in source

| tweak | what it does |
|---|---|
| ClearDock | removes the glass behind the floating dock (iPhone Duo, iPad) |
| LabelFade | fades or hides the names under the icons |
| NoPageDots | hides the page dots |

A source of your own: `source_template/`.

## Local settings profiles by Lober26

In **Tweaks → Settings profiles → Import .deb profile**, select a file in Files,
review its values and confirm. The [Compact NetHUD example](docs/NetHUD-Compact-Lober26.deb)
sets text size to 8 and top offset to 1. Each built-in tweak has one profile slot.
Replacing a profile removes the old one and leaves the new one off. Enable the
profile and the built-in tweak separately. Switch off the profile before editing
the original settings. Switching off or swiping to remove restores the original
values. Some settings only take effect when the tweak next starts.

To create a profile, edit [the example](docs/nethud.json) and run with Node.js 20+:

    node tools/profile.mjs docs/nethud.json compact.deb

Use exactly `name`, `tweak`, and a nonempty `values` object. The app checks the
device's built-in tweaks and their keys, types, ranges, steps and choices in
`jinsb/Prefs.m`. Use JSON booleans for switches. Text is limited to 64 UTF-16
units. The builder packages JSON; final settings validation runs in the app.

This importer only reads the builder's uncompressed `.deb` layout: `debian-binary`,
`control.tar` with `./control`, and `data.tar` with `./usr/share/jinsb/profile.json`
(up to 8192 bytes). It never installs system files or executes package code.
Native tweak packages and Sileo-lite scripts are unsupported. Open the example
in jinsb only. Test the archive reader with `node tools/test-profile.mjs` using
Clang with the WebAssembly target and wasm-ld.

## Build

    TEAM=<team id> BID=<bundle id> ./build.sh
    tools/make_fat.sh build/Build/Products/Debug-iphoneos/jinsb.app out     # one app for every device

## Licence

terminus is GPL-3.0. Its third-party parts and the tweak sources keep their own licences. `jinsb/Cylinder` is from [ios-cylinder](https://github.com/vishalvinjapuri/ios-cylinder) (AGPL-3.0), with Lua (MIT) and the effect scripts of Cylinder and Cylinder Reborn (MIT); the licence texts are in that folder.
