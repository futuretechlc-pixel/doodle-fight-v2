# VEILBREAK Android Build and Export Guide

## Current project status

This package supplies Android-oriented landscape UI and touch input, but does not change project.godot or add Android export presets. The repository baseline intentionally reserves shared project configuration and Android configuration changes for explicit human-owner approval.

## Required toolchain

1. Install Godot 4.7.2 (target 4.7.x) with the matching Android export templates installed through the editor's export-template manager.
2. Install a supported OpenJDK 17 distribution and verify java -version.
3. Install Android Studio or the Android command-line tools, including Android SDK Platform Tools and the SDK platform/build-tools version supported by the installed Godot 4.7.2 release.
4. Accept the Android SDK licenses and verify adb --version.
5. In Godot Editor > Editor Settings > Export > Android, configure the Java SDK path and Android SDK path. Keep paths local to the developer machine; do not commit machine-specific paths or signing credentials.

## Export setup

1. Open the repository's project.godot in Godot 4.7.2.
2. Open Project > Export and add an Android preset.
3. Set a reverse-DNS package identifier. Suggested starting identifier: com.futuretechlc.veilbreak. The human owner must confirm ownership and uniqueness before publishing.
4. Set screen orientation to Landscape. The existing project setting uses landscape orientation; confirm the generated preset agrees.
5. Use the canvas_items stretch mode and expand aspect at 1280 × 720 logical resolution.
6. Use the Mobile renderer with Compatibility rendering as configured by the scaffold, then validate on actual target hardware.
7. Add only permissions required by implemented features. The current offline single-player prototype has no networking, location, contacts, microphone or storage permission requirement. Do not add permissions speculatively.
8. Keep release keystores, passwords, export presets containing signing details, APK/AAB outputs and local SDK configuration out of Git. The repository .gitignore already excludes signing material and build outputs.

## Build and device validation

- Run a debug Android export from the editor or headless editor once SDK/JDK/template paths are configured.
- Install with adb install -r <debug-apk> and launch on a landscape Android device.
- Verify simultaneous joystick + attack touches, Android system-navigation interruption, focus loss/recovery, safe areas, 16:9 / 19.5:9 / 20:9 layouts, settings persistence, and sustained 60 FPS.
- Measure input latency and touch target dimensions in physical dp on target hardware. Logical viewport pixels are not automatically equal to Android dp.

## Prerequisite checklist

- [ ] Godot 4.7.2 executable and matching export templates installed.
- [ ] OpenJDK 17 installed and selected in Godot Editor Settings.
- [ ] Android SDK command-line tools / Android Studio installed.
- [ ] Android SDK path and required platform/build-tools selected.
- [ ] Android export preset created locally and package ID confirmed by the owner.
- [ ] Debug device or emulator available with ADB access.
- [ ] Landscape orientation and minimal permissions reviewed.
