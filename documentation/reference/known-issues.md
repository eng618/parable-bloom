# 📖 Reference: Known Constraints & Platform Compatibility

This document serves as an information-oriented technical reference detailing supported platforms, runtime requirements, known operational constraints, and development troubleshooting notes for **Parable Bloom**.

---

## 📱 Supported Platforms & System Requirements

| Target Platform | Minimum OS / Runtime                                                  | Recommended Environment       | Notes                                                          |
| :-------------- | :-------------------------------------------------------------------- | :---------------------------- | :------------------------------------------------------------- |
| **iOS**         | iOS 16.0+                                                             | iPhone 12+ / iPad (10th gen+) | Hardware-accelerated Metal rendering via Flutter Flame engine. |
| **Android**     | Android 5.0 (API 21+)                                                 | Android 11+ (API 30+)         | Supports ARM64, ARMv7, and x86_64 architectures.               |
| **Web (PWA)**   | Evergreen browsers (Chrome 119+, Safari 17+, Firefox 120+, Edge 119+) | Modern desktop/tablet browser | WebGL 2.0 and WebAssembly enabled.                             |
| **macOS**       | macOS 11.0 (Big Sur)+                                                 | macOS 14 (Sonoma)+            | Apple Silicon & Intel Universal binary.                        |

---

## ⚙️ Platform Behaviors & Operational Notes

### 1. Web Audio Autoplay Policies

- **Behavior**: Modern web browsers restrict audio playback until a direct user gesture (tap/click) occurs on the document. `assets/audio/background.mp3` is a 128 kbps, 44.1 kHz, ~2.7 minute loop (~2.5 MB), streamed from disk, so a first tap can still arrive while that file is loading.
- **Handling**: `BackgroundAudioController` loads the loop without playing it, remembers the first gesture even if it arrives during that load, and starts playback when both the file and a gesture are ready. A rejected `play` forgets the gesture so a later tap can try again. Leaving the app pauses the music voice in place on `paused`, `hidden`, and `detached`, stops sound-effect voices, and releases the audio session. `inactive` does not stop the music. The user's music toggle stays separate from that suspension. Playback goes through `flutter_soloud`. Web uses the main-thread build: Firebase Hosting does not send `Cross-Origin-Opener-Policy` or `Cross-Origin-Embedder-Policy`, which the AudioWorklet build needs and which would break Firebase Auth popups.

### 2. Android music and sound effects

Updated 2026-12-24.

- **Startup**. The app configures `GardenAudioSession` and initializes SoLoud before starting the UI. Both controllers read the same mixer through Riverpod. Flutter's `BindingBase.debugBindingType()` always returns null in release builds, so it cannot establish whether audio is available.
- **Playback**. The protected background loop streams from disk and short cues load into memory. The two switches use independent Hive settings and default to on. Screenshot builds deliberately skip mixer initialization.
- **Focus**. Android focus requests use game usage, music content type and focus gain. The low-latency SoLoud backend ignores the AAudio attribute override. On resume the app requests focus before resuming the existing loop.
- **Release check**. On a physical device with media volume up, cold-start a normal release build. Listen for music, a menu cue and a vine slide. Disable each channel separately and reopen the app to verify the saved preferences. Background and resume once, checking for a single loop. If both channels stay silent, check startup logs for `SoLoud init failed` or `Audio session configuration failed`.

### 3. Canvas Scaling & Viewport Adaptability

- **Behavior**: Larger puzzle grids (such as the _Transcendent_ tier 16×20 boards) dynamically scale to preserve the playable area on compact mobile displays (e.g., iPhone SE or narrow aspect ratio Android devices).
- **Control**: A level eases out onto the whole grid, including when you leave and come back. During play, pinch and the on-screen zoom controls still move the camera, and the reset control returns to that opening frame.

### 4. Offline-First Cloud Synchronization

- **Behavior**: Game progress is stored locally in `Hive` and synchronizes asynchronously with Cloud `Firestore` when network connectivity is detected.
- **Merge Strategy**: When an anonymous guest player signs in with a permanent account, local progress merges seamlessly with cloud progress records using maximum level completion timestamps.

---

## 🛠️ Developer Environment & Troubleshooting

### Go Level Builder Toolchain

- **Requirement**: Go `1.27.1` is the canonical version across the entire workspace.
- **Validation**: Run `task lb:test` or `task lb:build` to verify level generation tools.

### iOS Builds Use Swift Package Manager (2026-10)

- **Behavior**: All iOS plugins resolve through Swift Package Manager, like macOS; the CocoaPods integration (`Podfile`, `Pods/`, pod xcconfig includes) has been removed from `ios/`.
- **Deployment target**: The Runner project keeps `IPHONEOS_DEPLOYMENT_TARGET = 16.0` natively (previous Podfile `post_install` hook forced the same value per pod; no longer needed).

### iOS CocoaPods Deployment Target (iOS 16.0) — pre-2026-10 (resolved)

- **Behavior (historical)**: Newer transitive Swift frameworks (e.g. `Promises`, `FirebaseSessions`) specified a minimum deployment target of iOS 16.0, enforced via the old `Podfile` `post_install` hook. Superseded by the SPM migration: the project-level target is set natively.

### macOS Builds Use Swift Package Manager (2026-10)

- **Behavior**: All macOS plugins resolve through Swift Package Manager; the CocoaPods integration (`Podfile`, `Pods/`, pod xcconfig includes) has been removed from `macos/`.
- **Gotcha (resolved)**: The old Podfile `post_install` hook forced `MACOSX_DEPLOYMENT_TARGET = 11.0` on every pod, which modern Xcode rejects (minimum 12.0). With SPM the deployment target comes from the Runner project itself (12.0+).
- **Gotcha (resolved)**: The `FlutterFire: flutterfire upload-crashlytics-symbols` build phase derived its SPM checkout path from an Xcode `DerivedData` regex that never matches Flutter's build layout. The phase now walks up from `BUILT_PRODUCTS_DIR` to find `SourcePackages/checkouts/firebase-ios-sdk/Crashlytics/run` and skips gracefully (with a log line) when it is absent, instead of failing the build.

### Disk Pressure From Build Caches (2026-10)

- **Behavior**: Flutter iOS/macOS build trees plus SwiftPM checkouts (Firebase/gRPC) can reach 40GB+ per platform; when the data volume nears 0 free space, builds fail with `No space left on device` (`errno=28`) in unrelated-looking steps (manifest compilation, linking).
- **Recovery**: Run `task clean:all` — one shot `flutter clean`, then clears the Nx cache, Go build/test caches (`.gotmp`, `.gocache`), Next.js build output, and the level-builder binary. It prints free-space before/after. Never trust a weird build failure on a nearly-full disk: check `df -h /System/Volumes/Data` first.

### Headless Test Execution

- **Behavior**: In headless CI environments, Flutter widget tests and Flame component tests operate via automated test bindings without requiring physical GPU context.
- **Validation**: Execute `task validate` or `task flutter:test` to run the complete automated test suite.

### Android Release Build: R8 Play Core Missing Classes

- **Behavior**: `flutter build appbundle --release` runs `:app:minifyReleaseWithR8`, which fails under AGP 8.x strict mode with `Missing class com.google.android.play.core.*` referenced from the Flutter engine (`FlutterPlayStoreSplitApplication`, `PlayStoreDeferredComponentManager`). The app does not use deferred components.
- **Configuration**: `android/app/proguard-rules.pro` includes `-dontwarn com.google.android.play.core.**` to suppress these engine-only references while keeping R8 shrinking enabled. Do not add a `play:core` dependency to fix this.
- **Toolchain**: Gradle wrapper `9.5.0`, Android Gradle Plugin `9.3.1`, Kotlin Android plugin `2.4.21`. Flutter stable fails the build below Gradle 9.3.1 and AGP 9.1.1, and AGP 9.3 requires Gradle 9.5. `android.newDsl=false` and `android.builtInKotlin=false` stay set. Google services is `4.5.0` and the Crashlytics Gradle plugin is `3.0.8`. Older Kotlin compilers cannot read Kotlin metadata 2.4.0 inside current Firebase and Play Services artifacts, so `compileReleaseKotlin` fails before R8. JVM target lives in `kotlin { compilerOptions }` because Kotlin 2.4 rejects the string `kotlinOptions.jvmTarget` setter. Publish runs Gradle on JDK 21. AGP 9.3 release lint crashes on JDK 17 with `NoSuchMethodError: java.util.List.removeLast()` while analyzing `firebase_core`. The app bytecode target stays JVM 17.

### Android Release Shrinking

- **Behavior**: Release builds set `isMinifyEnabled` and `isShrinkResources` in `android/app/build.gradle.kts`. Both follow `-Pshrink=false`.
- **Validation**: 2026-10-31 local `flutter build appbundle --release` wrote `app-release.aab` and R8 8.11.18 mapping plus `resources.txt` under `build/app/outputs/mapping/release/`. The bundle was signed with a throwaway keystore, not the Play key, and was not uploaded.

### Android Release: AD_ID Permission vs Play Console Declaration

- **Behavior**: `firebase_analytics` transitively contributes `com.google.android.gms.permission.AD_ID` to the merged manifest. Google Play rejects uploads when the AAB contains this permission but the Play Console advertising-ID declaration says "No".
- **Configuration**: `android/app/src/main/AndroidManifest.xml` strips it via `tools:node="remove"` (the app serves no ads). If ad-ID usage is ever needed, update the Play Console declaration instead of removing the rule silently.

---

## 📬 Reporting Issues

If you discover a bug, UI defect, or functional anomaly during development:

1. Check existing open issues on [GitHub Issues](https://github.com/eng618/parable-bloom/issues).
2. For security considerations or sensitive findings, refer to the private project security guidelines or contact the maintainers directly.
3. Open a detailed GitHub issue with reproduction steps, platform, and log outputs.
