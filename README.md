# AI Photo Rescue

Android photo triage app. The first milestone imports multiple images through Android's document picker (GetMultipleContents) and performs a local Laplacian-variance sharpness estimate. Original files are never modified or deleted.

## Current milestone
- Multi-select image import (device-dependent; no app-imposed 150-photo cap)
- Local sharpness screening
- Three review groups: sharp, review/rescue, blurry
- Safe workflow: no automatic deletion
- Dark Compose interface

## Build
Requires JDK 17, Android SDK 35 and Gradle 8.10.2.

```bash
gradle assembleDebug
```

Image selection uses the compatibility ACTION_GET_CONTENT flow rather than the Android Photo Picker contract, which can fail on some OEM gallery implementations. The first sharpness score is a heuristic, not a definitive measure of photographic quality. Motion blur, subject-specific focus and intentional background blur require later, more advanced analysis.
