# Design

## Context

See `proposal.md` for motivation. `Profile` is kept alive in `JournalShell`'s `IndexedStack`, while its two training actions wait on Firestore before opening UI. Device scripts use exact accessibility text, and the migration test currently follows the moving `origin/main` ref for its legacy build.

## Goals / Non-Goals

**Goals:** Prevent delayed Profile actions from duplicating or opening over a different destination, keep loading and validation feedback accurate, and make the device checks match the current interface.

**Non-Goals:** Change stored data, add dependencies, redesign Profile, or change any behavior beyond the existing interface and interpretation requirements.

## Decisions

- Pass Profile's selected state from `JournalShell` through a builder. Keep one in-flight read lock in Profile and recheck both selected-tab state and route currency before opening the editor or dialog. This is smaller and safer than moving the Firestore read into both destination screens.
- Reuse `JournalRow` for the busy indication and semantics, rather than adding a separate loading surface. Disable both training actions while the shared settings read is pending.
- Normalize only the `x`/`×` separator between a unit-bearing weight and a comma-separated rep list before applying the existing token parser. This keeps the established weight-sequence parser and decimal-comma safeguards intact.
- Update the shell scripts to use exact current semantics labels and make `LEGACY_REF` default to the PR base commit `f3b97fbd483c1b60306a78f27d8e8e9cc066b0ea`, while retaining an explicit environment override for intentional local testing.

## Risks / Trade-offs

- [Profile's selected state is not propagated] → Cover a delayed read while switching tabs in a widget test.
- [Parser normalization affects nearby shorthand] → Keep both requested examples and the existing `26.3x28.8x31.3kg 12x12x10rps` case in the same regression suite.
- [Device checks alter emulator app data] → Run only on an Android emulator with Firebase emulators, as the scripts require; if unavailable, report the limitation without substituting a physical device.

## Migration Plan

No data migration is needed. Run focused Flutter tests and analysis, OpenSpec validation, and both device scripts when an emulator is available. Rollback is limited to reverting the scoped code and script changes.
