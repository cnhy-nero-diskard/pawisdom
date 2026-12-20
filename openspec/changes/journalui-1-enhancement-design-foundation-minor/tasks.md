# Tasks

## 1. Inventory and references

- [x] 1.1 Create `docs/design/journal-ui/inventory.md` with every reachable Flutter and Android surface, using the columns in design decision 5. Assign each surface to its owning `journalui` change and mark the boundaries the system owns (keyboard, pickers, Google consent, permissions, installer, notification layout). Verify by searching `lib/` and `android/` for routes, `showDialog`, `showModalBottomSheet`, `SnackBar`, `MaterialBanner`, `PopupMenuButton`, notification channels and manifest activities: every hit has a row.
- [ ] 1.2 Owner checkpoint: prepare light and dark references for the shared components, then get the owner's approval before starting group 3. Verify the references are stored in `docs/design/journal-ui/` and the inventory records the approval.

## 2. Theme and type

- [ ] 2.1 Add the semantic role extension and the light and dark themes, and set `darkTheme` and `themeMode: ThemeMode.system` on `WorkoutJournal`. Verify with a unit test that computes contrast for every role pair in both appearances, and a widget test that changes platform brightness and checks the resolved roles.
- [ ] 2.2 Bundle the serif and sans-serif typefaces and register their licences. Define the type scale and tabular figures. Verify with a widget test that headings and metrics resolve to the bundled families, and that both licences appear in `LicenseRegistry`.
- [ ] 2.3 Extend the workout integration test: switch the platform to dark while a workout with text and a running rest timer is open. Verify on the emulator that the draft text and the remaining rest time are unchanged, and that the next dialog uses dark roles.

## 3. Shared components

- [ ] 3.1 Build the shared components from design decision 3, with semantics, 48 dp targets, focus outlines and `disableAnimations` handling. Verify with widget tests covering loading, empty, error, disabled, selected, busy and success. Each test checks `androidTapTargetGuideline`, `labeledTapTargetGuideline` and `textContrastGuideline` in both appearances, keyboard traversal in the dialog, and immediate transitions with animations off.
- [ ] 3.2 Document when to use each component in `docs/design/journal-ui/components.md`. Verify that each documented component has a harness case from 4.1.

## 4. Visual harness

- [ ] 4.1 Add the tagged golden harness: synthetic data, a controlled clock, bundled fonts loaded, and light, dark, and 320 dp at 200% text variants for each shared component. Declare the `golden` tag in `dart_test.yaml` and generate references on Linux. Verify that `flutter test` passes on the CI runner and `flutter test --exclude-tags golden` passes on macOS.
- [ ] 4.2 Run `flutter analyze` and `flutter test`. Verify both are clean.

## Workflow follow-up

- Open the PR into `feat/enhancement-training-journal-ui-minor`, not `main`.
- After review, archive this change on the integration branch and sync the `interface-design` spec.
