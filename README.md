# AI Photo Rescue

Android photo triage app. The first milestone imports multiple images through Android Photo Picker and performs a local Laplacian-variance sharpness estimate. Original files are never modified or deleted.

## Current milestone
- Multi-select image import (up to 500)
- Local sharpness screening
- Three review groups: sharp, review/rescue, blurry
- Safe workflow: no automatic deletion
- Dark Compose interface

## Build
Requires JDK 17, Android SDK 35 and Gradle 8.10.2.

```bash
gradle assembleDebug
```

The first sharpness score is a heuristic, not a definitive measure of photographic quality. Motion blur, subject-specific focus and intentional background blur require later, more advanced analysis.
