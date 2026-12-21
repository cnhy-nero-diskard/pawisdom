# Design

## Context

- `android/app/build.gradle.kts` sets `applicationId = "dev.diskard.pawisdom"` in `defaultConfig`. Release builds sign with the release key, while debug and profile builds sign with the debug key. The Flutter Gradle plugin creates `profile` with `initWith(debug)` when it is applied, which happens before the app's own `buildTypes` block runs. A suffix set only on `debug` would therefore not reach `profile`.
- The manifest names its components relative to the namespace (`.MainActivity`, `.HealthPrivacyActivity`, `.HealthPermissionUsage`). The update `FileProvider` authority is `${applicationId}.updates`. Kotlin code reads `packageName` at runtime everywhere except `UpdateArchive.kt`, which hard-codes the release ID. That code runs only when update checks are on, and `lib/main.dart` turns them on only when `kReleaseMode` is set.
- In Dart, `appPackage` in `lib/connection/config.dart` is the package that `google-services.json` import, Google discovery and the setup copy all match against.
- `tool/device_checks.sh` sets `pkg=dev.diskard.pawisdom`. The connection and migration checks build `--debug` APKs and `run-as`/uninstall `$pkg`. `tool/smoke_public_apk.sh` sources the same helper but installs a release APK. The migration check builds its legacy app from `origin/main`.
- The launcher label is the literal `android:label="Pawisdom"`.

## Goals / Non-Goals

**Goals:**
- Debug and profile builds can be installed, run and removed without touching the release app.
- Each build connects to the Firebase Android app registered for its own ID.

**Non-Goals:**
- Separating the debug app's Firestore data from the release app's. A debug build signed in to the same project and account reads and writes the same journal, as it does today.
- A different launcher icon for debug builds.
- Renaming the namespace, Kotlin package, Dart package or channel names.
- Moving data from a debug build that was installed under the old ID.

## Decisions

- **Suffix `.debug`, shared by debug and profile.** Both are signed with the debug key, so they can replace each other but never the release app. Sharing one ID needs one extra Firebase registration rather than two. It also keeps the Dart rule binary: release builds versus everything else. Alternative: a separate `.profile` ID. That would mean a third Firebase app and debug token for a build type that is rarely installed. Alternative: change only the debug ID. Profile builds would still collide with the release app.
- **Set the suffix explicitly on both `debug` and `profile`** with `applicationIdSuffix = ".debug"`, using `getByName("profile")`. This doesn't depend on Gradle evaluation order (see Context). The namespace stays `dev.diskard.pawisdom`, so R, BuildConfig and the relative manifest names don't change.
- **Label through a manifest placeholder.** `defaultConfig` sets `manifestPlaceholders["appLabel"] = "Pawisdom"`, `debug` and `profile` override it with "Pawisdom Debug", and the manifest uses `android:label="${appLabel}"`. Alternative: a `strings.xml` resource per source set. It works too, but it adds a resource file in `src/profile` and duplicates the name.
- **Choose the Dart package by build mode.** `appPackage` becomes `kReleaseMode ? 'dev.diskard.pawisdom' : 'dev.diskard.pawisdom.debug'`. Flutter's build mode and the Gradle build type always match: `flutter build apk --release` builds the `release` variant. A small pure function, `packageFor(release:)`, backs the constant, so unit tests (which run in debug mode) can check both branches. Alternative: read the package from Android over the platform channel. That's exact, but asynchronous. `appPackage` is used as a constant default parameter and in synchronous error messages, so the change would spread through config, discovery and setup.
- **Leave `UpdateArchive.kt` alone.** Update checks never run in debug or profile builds. If they did, the hard-coded release ID would make the updater reject anything but a release APK, which is safer than following the running package.
- **Device helpers default to the debug ID.** `device_checks.sh` sets `pkg=dev.diskard.pawisdom.debug`, because every check that sources it except the public smoke test installs debug APKs. `smoke_public_apk.sh` sets `pkg=dev.diskard.pawisdom` after sourcing it. The connection and migration checks then never uninstall the release app, even on a real phone.
- **The migration check's legacy build ref can be overridden.** `LEGACY_REF` defaults to `origin/main`, following the `EMULATOR_HOST` override style. Until this change merges, `origin/main` still builds the legacy app under the release ID, so the branch's own verification runs the check with `LEGACY_REF=HEAD`. Once merged, the default works again.
- **Separate local client config for debug runs.** `firebase-client.local.json` keeps the release app's values for personal release builds. Debug runs use `firebase-client.debug.local.json`, which holds the `dev.diskard.pawisdom.debug` app's values and is git-ignored. Compiled values aren't checked against the package, so reusing the release file would mostly work. It would still leave App Check debug tokens and API key restrictions tied to the wrong app.

## Risks / Trade-offs

- [The owner's Firebase project has no `dev.diskard.pawisdom.debug` app yet, so debug-build setup reports "no Android app"] → An owner step, documented in the README and done before device verification. It's a live console change, so the owner does it or approves it.
- [App Check debug tokens are registered per Firebase app] → The README tells you to register the debug build's token under the debug app. The `APP_CHECK_DEBUG_TOKEN` define is unchanged.
- [Google discovery from a debug build needs an Android OAuth client for the debug ID and the debug SHA-1] → `docs/release.md` already describes a temporary debug client. It will name the new package.
- [Unit tests and fixtures assume `appPackage` is the release ID] → Fixtures already use the `appPackage` constant. `test/release/check_apk_test.dart` uses the release literal for release APK checks, which is still correct.
- [A debug build on the owner's project shares the release app's journal] → Accepted, and unchanged from today (see Non-Goals). Emulator mode or a separate project keeps test data out.

## Migration Plan

1. Owner: register the Android app `dev.diskard.pawisdom.debug` in project `pawisdom`, write its client config to `firebase-client.debug.local.json`, and register a debug token under it.
2. On a device with an old debug build installed as `dev.diskard.pawisdom`, that build is the "release" package with the debug signer. Uninstall it once, then install the release build. A phone that only has the release app needs nothing.
3. Install the debug build. It appears as "Pawisdom Debug" and asks for Health Connect access.

Rollback: revert the change. Debug builds go back to `dev.diskard.pawisdom`, and the `.debug` app can be uninstalled on its own without touching the release app.
