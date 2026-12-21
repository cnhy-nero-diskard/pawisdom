# Proposal

Source issue: none. The change follows an incident in which a coding session uninstalled the release app from the owner's phone to install a debug build. Prerequisite changes: none.

## Why

Every build type installs as `dev.diskard.pawisdom`, but debug builds are signed with the debug key and release builds with the release key. Android refuses to install one over the other, so the only way to put a debug build on a phone with the release app is to uninstall the release app and lose its local state and Health Connect access. A separate ID for non-release builds lets both install side by side, as they do in the owner's other apps.

## What Changes

- Debug and profile builds install as `dev.diskard.pawisdom.debug` and show the launcher label "Pawisdom Debug". Release builds keep `dev.diskard.pawisdom` and the label "Pawisdom". Installing or uninstalling a debug build no longer touches the release app.
- Firebase setup in a debug or profile build (Google discovery and `google-services.json` import) looks for the Android app registered under the debug ID. Public and personal release builds keep looking for `dev.diskard.pawisdom`.
- The host-driven device checks install, inspect and uninstall the debug ID only. The public APK smoke test keeps targeting the release ID.
- Docs: registering the debug Android app and its App Check debug token in the owner's project, the debug OAuth client for discovery, a separate local client config for debug runs, and removing the "uninstall any debug build first" step from personal-build installs.
- Unchanged: release signing, the in-app updater (it already runs only in release builds), the Kotlin namespace and package, the Dart package and the channel names.

## Capabilities

### New Capabilities
<!-- None. -->

### Modified Capabilities
- `app-identity`: the application ID now differs by build type, Firebase registration covers both IDs, the Health Connect privacy entry resolves under either ID, and non-release builds show a distinct launcher label.

## Impact

- `android/app/build.gradle.kts`: an ID suffix and label for the `debug` and `profile` build types; `android/app/src/main/AndroidManifest.xml`: the label comes from the build type.
- `lib/connection/config.dart`: the package the Firebase client configuration must target follows the build mode. Its callers in discovery, import and setup are unchanged.
- `tool/device_checks.sh`, `tool/smoke_public_apk.sh`, `tool/test_migration_device.sh`.
- `README.md`, `docs/release.md`, `.gitignore`.
- Firebase project `pawisdom` (owner action, live settings): register the Android app `dev.diskard.pawisdom.debug` and its App Check debug token. A Google Cloud Android OAuth client for the debug ID is needed only to try discovery from a debug build.
- Devices: a debug build already installed as `dev.diskard.pawisdom` is replaced by a separate app. The first debug install under the new ID starts with empty local state and asks for Health Connect access again. Journal data lives in Firestore and comes back after sign-in.
