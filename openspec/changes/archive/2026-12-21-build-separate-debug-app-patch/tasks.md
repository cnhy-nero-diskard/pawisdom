# Tasks

## 1. Build types

- [x] 1.1 In `android/app/build.gradle.kts`, set `manifestPlaceholders["appLabel"] = "Pawisdom"` in `defaultConfig`, and give the `debug` and `profile` build types (`getByName("profile")`) `applicationIdSuffix = ".debug"` and the placeholder "Pawisdom Debug". Change `android:label` in `android/app/src/main/AndroidManifest.xml` to `${appLabel}`. Run `flutter build apk --debug` and `flutter build apk --profile`, then verify that `aapt2 dump badging` on each APK prints `package: name='dev.diskard.pawisdom.debug'` and `application-label:'Pawisdom Debug'`
- [x] 1.2 Verify the release variant keeps its identity: `./gradlew :app:processReleaseManifest` (run from `android/`) succeeds, and the merged release manifest under `build/app/intermediates/` has `package="dev.diskard.pawisdom"` and `android:label="Pawisdom"`. Signing isn't needed for this task. If release signing is configured, also check `aapt2 dump badging` on a release APK

## 2. Firebase package by build mode

- [x] 2.1 In `lib/connection/config.dart`, add `packageFor({required bool release})` returning `dev.diskard.pawisdom` or `dev.diskard.pawisdom.debug`, and define `appPackage` as `packageFor(release: kReleaseMode)`. Add unit tests under `test/connection/` that check both results, and that `parseGoogleServices` picks the `.debug` client from a file that lists both apps in a debug-mode test run. Verify `flutter test test/connection` passes
- [x] 2.2 Verify the existing setup and discovery tests still pass unchanged with `flutter test`, and that `git grep -n "dev.diskard.pawisdom" lib` shows the literal only in `lib/connection/config.dart`

## 3. Device checks

- [x] 3.1 Set `pkg=dev.diskard.pawisdom.debug` in `tool/device_checks.sh`, and set `pkg=dev.diskard.pawisdom` in `tool/smoke_public_apk.sh` right after it sources the helper. Update both scripts' header comments. Verify with `bash -n` on both files and `git grep -n "pkg=" tool`
- [x] 3.2 In `tool/test_migration_device.sh`, build the legacy app from `${LEGACY_REF:-origin/main}` and document `LEGACY_REF` next to `EMULATOR_HOST` in the header. Verify with `bash -n tool/test_migration_device.sh`

## 4. Docs

- [x] 4.1 Add `firebase-client.debug.local.json` to `.gitignore`, and verify with `git check-ignore -v firebase-client.debug.local.json`
- [x] 4.2 Update `README.md`: debug and profile builds install as `dev.diskard.pawisdom.debug` ("Pawisdom Debug") next to the release app; the owner registers that Android app in project `pawisdom`, keeps its client config in `firebase-client.debug.local.json` for `flutter run`, and registers App Check debug tokens under it. Verify the documented `flutter run --dart-define-from-file=firebase-client.debug.local.json` command matches the file name in `.gitignore`
- [x] 4.3 Update `docs/release.md`: remove the "uninstall any debug build first" step from installing a personal build (keep a note for devices that still hold a debug build under the old ID), and name `dev.diskard.pawisdom.debug` as the package for the temporary debug OAuth client. Verify `git grep -n "adb uninstall dev.diskard.pawisdom" docs README.md` returns no match

## 5. Required checks and device verification

- [x] 5.1 Run the Flutter checks in the README (`flutter pub get`, `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, `flutter test`, `flutter build apk --debug`) and verify all pass
- [x] 5.2 Owner step, done or approved by the owner: register the Android app `dev.diskard.pawisdom.debug` in Firebase project `pawisdom`, and save its client config as `firebase-client.debug.local.json`. Verify by listing the project's Android apps (`firebase apps:list ANDROID --project pawisdom`): both packages appear
- [x] 5.3 On an emulator cold-booted on the host GPU, install a release build, open it and grant Health Connect access, then install the debug build. Verify `adb shell pm list packages | grep pawisdom` lists both packages, the app drawer shows "Pawisdom" and "Pawisdom Debug", and `adb uninstall dev.diskard.pawisdom.debug` leaves the release app installed with its state and Health Connect access intact
- [x] 5.4 In the debug build, grant Health Connect access, open the app's privacy information from Health Connect's permission screen, and verify the debug build's health data privacy screen appears
- [x] 5.5 Run the device checks against the emulators: `tool/test_connection_device.sh` and `LEGACY_REF=HEAD tool/test_migration_device.sh`, each under `firebase emulators:exec` as their headers describe. Verify both report no failures, and that the release app installed in 5.3 is still present afterwards

## Workflow follow-up

- Archive the change once the PR is merged, so `app-identity` is synced into `openspec/specs/`.
