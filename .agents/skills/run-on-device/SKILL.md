---
name: run-on-device
description: Build, install, and launch Pawisdom in debug mode on a selected Android emulator or phone. Use when asked to run the app on a device from the current checkout or a named Git worktree.
---

# Run on device

1. Use the current checkout unless a worktree was named. Resolve it with `git worktree list` and confirm its branch and `pubspec.yaml`. Run all build commands there; don't switch the original checkout. Read the device and Firebase sections of that checkout's `README.md`.
2. Use `flutter devices` to find the requested Android target. Prefer an Android emulator when no device is specified; ask if the choice is ambiguous or only a phone is available. Start the requested AVD if needed. If a requested wireless phone is missing, use `adb-wireless`. Use the selected ID with `flutter run -d` and the verified serial with `adb -s`; never install on all devices.
3. Use **live Firebase by default**, on both an Android emulator and a phone. From the selected checkout, run:

   ```sh
   flutter run -d "$device" --debug --no-resident --dart-define-from-file=firebase-client.debug.local.json
   ```

   Debug builds run as `dev.diskard.pawisdom.debug`, so use that Android app's client configuration, not the release app's `firebase-client.local.json`. If the selected checkout lacks the git-ignored file, pass the primary checkout's copy by absolute path (the first entry of `git worktree list`): `--dart-define-from-file="$primary/firebase-client.debug.local.json"`. If neither checkout has it, stop and point to the README setup; do not silently switch to local Firebase. Don't copy configuration between checkouts or print its contents. On a phone, remove any `adb reverse` routes for the Firebase emulators before launching the live build. If a protected feature is refused, the user can register the App Check debug token under `dev.diskard.pawisdom.debug` as the README describes. Keep the token private: save it to a file for the user rather than printing it.

   Use **local Firebase only when explicitly requested**. Choosing an Android emulator does not select Firebase emulators. Start them from the selected checkout with `firebase emulators:start --project demo-fitness-journal --only auth,firestore` and wait for readiness. Reuse a running instance only if it's the intended demo project with the intended rules; don't stop an unrelated process occupying the ports.

   For an Android virtual device, run:

   ```sh
   flutter run -d "$device" --debug --no-resident --dart-define=USE_FIREBASE_EMULATORS=true
   ```

   For a phone using local Firebase, route both emulator ports over the selected ADB connection and override the host:

   ```sh
   adb -s "$serial" reverse tcp:9099 tcp:9099
   adb -s "$serial" reverse tcp:8080 tcp:8080
   flutter run -d "$device" --debug --no-resident --dart-define=USE_FIREBASE_EMULATORS=true --dart-define=EMULATOR_HOST=127.0.0.1
   ```

   The emulators have their own test accounts. Tell the user to create a test account in the app rather than signing in with their live account.
4. Wait for Flutter to finish building, installing, and launching before reporting success. The debug build installs as Pawisdom Debug next to the release app (`dev.diskard.pawisdom`): leave the release app installed. If signers conflict with an existing install, stop and report it; never uninstall or clear app data without permission. Report the checkout, branch, device, Firebase mode, and launch result. Leave Firebase emulators serving a successful local run and tell the user how to stop them.
