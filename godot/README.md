# MUSHING: White Trail (Godot port)

This folder contains the new Android-first Godot project. The existing browser game in the repository root remains untouched.

## Target
- Godot 4.8 stable
- GDScript
- 3D stylized art direction
- Android-first portrait layout
- Mobile/Compatibility renderer
- Target: smooth 60 FPS on supported devices, with scalable settings

## Open the project
Open this folder in Godot 4.8 or newer:
`godot/project.godot`

Main scene:
`godot/scenes/main.tscn`

## Current prototype
- Stylized winter environment
- Follow-style camera
- Basic sled and placeholder dog team
- Three-lane swipe steering
- Distance HUD
- Keyboard arrows for desktop testing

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
7. Automated Android builds, device testing and release prep.
