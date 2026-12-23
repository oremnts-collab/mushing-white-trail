# MUSHING: White Trail (Godot port)

This folder contains the new Android-first Godot project. The existing browser game in the repository root remains untouched.

## Target
- Godot 4.8 stable
- GDScript
- Stylized 3D art direction
- Android-first portrait layout
- Compatibility renderer for broad Android device support
- ARM64 Android debug APK

## Open the project
Open this folder in Godot 4.8 or newer:
`godot/project.godot`

Main scene:
`godot/scenes/main.tscn`

Android export preset:
`godot/export_presets.cfg`

## Current prototype
- Stylized winter environment
- Follow-style camera
- Basic sled and placeholder dog team
- Three-lane swipe steering
- Distance HUD
- Keyboard arrows for desktop testing

## Build pipeline
GitHub Actions workflow: `.github/workflows/godot-android.yml`

It installs Godot 4.8, export templates, Java 17 and Android SDK packages, then exports a debug APK and stores it as a 30-day workflow artifact.

The APK is a development build, not a Play Store release. It is configured for ARM64 Android devices. The first successful build still needs installation and real-device testing.

## Migration principles
- Preserve the original HTML game on `main`.
- Develop the Godot port on `godot-port`.
- Reimplement gameplay systems in small, testable modules.
- Do not claim Android export is ready until a real APK has been built and installed on a device.

## Roadmap
1. Vertical slice: winter scene, sled, dogs, lane movement.
2. Obstacles, collisions, jump and slide.
3. Coins, score, run-end and restart loop.
4. Kennel, breeds, training and vet.
5. Economy, upgrades, offline rewards and save migration.
6. Menus, audio, settings and accessibility.
7. Device testing and release prep.
