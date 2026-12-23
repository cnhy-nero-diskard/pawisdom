# Proposal

## Why

The PR #56 review found regressions in Profile navigation, saved-routine feedback, workout shorthand parsing, and the Android device-check scripts. These fixes restore behavior already required by the existing specs and keep the end-to-end checks usable after the redesign lands.

## What Changes

- Mark Profile's asynchronous Routines and Personal shorthand reads as busy, suppress duplicate actions, and discard results if Profile is no longer current.
- Clear stale routine validation feedback when opening a saved routine.
- Parse comma-separated reps immediately after a weighted `x` or `×` separator without changing weight-sequence interpretation.
- Update device-check labels and custom-duration interaction to match the current UI; pin the migration script's legacy build to the pre-redesign base commit `f3b97fbd483c1b60306a78f27d8e8e9cc066b0ea`.
- Add focused regression tests for delayed Profile reads, saved-routine feedback, and both shorthand examples.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. The existing interface-design, journal-navigation, and workout-interpretation requirements already specify these behaviors; this change restores conformance and updates tests/tooling without changing the contract.

## Impact

Affected areas are `lib/profile.dart`, `lib/journal_shell.dart`, `lib/journal_components.dart`, `lib/routine.dart`, `lib/interpretation.dart`, their Flutter tests, and the Android device-check scripts. No API, dependency, or stored-data migration is required.
