# PKG Extractor for iOS

iOS port of [pkg-extractor-android](https://github.com/not-so-vishal/pkg-extractor-android):
extracts PS4 `.pkg` files (base games, updates, DLC) on the device.
Only PS4 packages are supported. Use it only with packages you own.

The extraction core is the same C++ code as the Android app (from
[shadPS4](https://github.com/shadps4-emu/shadPS4) / shadPS4Plus). Only the UI
(SwiftUI), the bridge (Objective-C++) and the build system are new.

## Get the unsigned IPA

1. Push this folder to a GitHub repository (branch `main`).
2. Open the **Actions** tab, workflow **Build unsigned IPA** (starts on push, or press *Run workflow*).
3. When it is green, download the artifact **PKGExtractor-unsigned-ipa** (it contains `PKGExtractor-unsigned.ipa`).
   Pushing a tag like `v1.0` also attaches the IPA to a GitHub Release.

## Install

An unsigned IPA cannot be installed directly. Sign it while installing with any of:
Sideloadly, AltStore / SideStore, or TrollStore (on supported iOS versions).
With a free Apple ID the signature lasts 7 days.

## Using the app

* **Choose PKG file** opens the Files picker. The file is read in place, it is not copied.
* Output goes to *On My iPhone › PKG Extractor › Extracted* by default (visible in the Files app),
  or to any folder you pick with **Choose folder…**.
* Keep the app open while extracting: iOS suspends background apps. The screen is kept awake automatically.
* Extraction stops by itself if less than 300 MB of storage is left.

## Build locally (macOS)

    brew install xcodegen
    xcodegen generate
    open PKGExtractor.xcodeproj

## Layout

    project.yml              XcodeGen project description (the .xcodeproj is generated)
    Sources/App              SwiftUI app
    Sources/Bridge           Objective-C++ bridge + extractor_adapter.cpp
    Native/                  shadPS4 sources used by the extractor, Crypto++, fmt
    .github/workflows        CI that produces the unsigned IPA

## What changed compared to the Android app

* `jni_bridge.cpp` + `NativeBridge.kt` → `PKGBridge.mm` (Objective-C++).
* `extractor_adapter.cpp`: Android logging removed, logic unchanged.
* `path_util.cpp`: macOS-only bundle helpers are skipped on iOS.
* Android-only pieces dropped: foreground service, "All files access", battery-temperature cooling mode, crash log collector.
* The Android UI is re-created in SwiftUI.

## License

GPL-2.0-or-later (see `LICENSE`). Crypto++ is Boost-licensed, fmt is MIT.
