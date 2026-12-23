# MUSHING: White Trail (Godot port)

Android-first Godot 4.8 project. The original HTML game remains untouched in the repository root and the Godot port is developed on `godot-port`.

## Current prototype milestone
- Portrait Android layout, Godot 4.8, GDScript and Compatibility renderer.
- Three lane track with visible lane divider guides.
- Swipe steering plus dedicated on-screen left, right, jump and slide controls.
- More forgiving obstacle collision timing.
- Main menu, run-end screen and restart-to-base flow.
- Persistent local career save using ConfigFile (`user://mushing_save.cfg`).
- Kennel upgrade screen: sled runners (speed), extra heart (starting lives), coin harness (coin rewards).
- Four-dog placeholder team, generated winter track, collectible coins and obstacles.

## Known limitations
- Art is still prototype geometry. Dogs, sled and environment need proper stylized assets, better animation, materials, lighting and VFX.
- Upgrade economy and menu are first-pass systems and need balancing and UX testing.
- No final audio, tutorial, cloud save, store or release signing yet.
- The APK is a debug build for ARM64 Android and must be tested on real devices.

## Open project
Open `godot/project.godot` in Godot 4.8 or newer.
Main scene: `godot/scenes/main.tscn`.

## Android build
GitHub Actions workflow: `.github/workflows/godot-android.yml`.
The workflow exports a debug APK and stores it as a 30-day artifact.

## Next milestones
1. Test three-lane steering and touch controls on device.
2. Refine obstacle telegraphing, jump/slide timing and collision feedback.
3. Replace placeholder dog and sled meshes with stylized production assets.
4. Build kennel/dog roster, breeds, training and vet systems.
5. Add sound, snow particles, camera feedback, progression balance and settings.
6. Profile performance and prepare release build.
