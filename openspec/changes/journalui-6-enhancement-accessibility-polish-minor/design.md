# Design

## Context

When this change starts, every screen uses the `journalui-1` theme and components. Changes 2 to 5 have redesigned and tested their own screens, and recorded references and evidence in `docs/design/journal-ui/inventory.md`. The golden harness renders light, dark and 320 dp at 200% text. The rest timer updates its displayed seconds every tick.

## Goals / Non-Goals

**Goals**

- The app-wide accessibility and feedback guarantees hold on every reachable surface, and the inventory proves it.
- The series ends with one verified end-to-end workout on the integration branch before it merges into `main`.

**Non-Goals**

- New features, and redesigns of screens that changes 2 to 5 already approved.
- Restyling surfaces the system owns.

## Decisions

### 1. The audit is driven by the inventory

Every inventory row needs evidence: a golden case, a widget or integration test name, or a dated emulator screenshot, for each state, in both themes.

- A gap in a shared component is fixed in the component.
- A gap on one screen is fixed in that screen.

**Alternative considered.** A free-form review misses rarely reached states such as a blocked migration or a declined install.

### 2. Timer semantics

The countdown isn't a live region, so the second-by-second changes stay silent. It reads as "Rest, 48 seconds left" on demand.

One voice announces completion:

- Android's own alert, when it arrives on time and nothing silences it. TalkBack reads out that notification even while the app is in front, so the header stays quiet and its notice has no label. TalkBack's focus moves there when the countdown it was on disappears. The native timer reports this as `spoken`.
- Otherwise a live region in the header, but only while Today is selected and its route is current. If Today is hidden by another tab or route, the deadline stays unannounced and the phone alert stays pending. When Today becomes visible, the live region announces the completion once and cancels an alert that could otherwise arrive late.
- A native `read` re-arms any future deadline using the notification and exact-alarm access available now. This keeps `spoken` aligned with the alarm that is actually scheduled when access changes during a rest.

The live region is a node of its own that outlives header layout changes, because Android announces a live region again whenever its node is recreated. For the same reason, the header line stays in the semantics tree behind the notice: TalkBack's focus would otherwise fall on the notice and read it a second time.

The confirmation of Finish has a time limit, which the workout-notes spec sets to 5 seconds by default. TalkBack needs most of that to read the title, so the limit is 30 seconds while a screen reader is on. When it runs out, the workout continues, so waiting longer risks nothing.

**Alternative considered.** `SemanticsService.announce` is deprecated in Flutter, and Flutter reports that Android does not support announcements.

**Alternative considered.** Announcing every 10 seconds still interrupts the user's writing.

### 3. Motion pass

Route every custom transition through the shared motion helpers from `journalui-1`, which honour `MediaQuery.disableAnimations`. That covers the header collapse, destination switches, expanding sections, sheets and the chart. Progress indicators keep running because they convey state.

### 4. How the integration branch reaches `main`

Once all six changes are archived on `feat/enhancement-training-journal-ui-minor`, that branch opens one PR into `main`, merged with the `merge-pr` skill. Whether to release is decided at that time.

### 5. Dialog titles use their actual layout width

`JournalWords` calculates the title's available width from the themed dialog inset and `AlertDialog`'s text-scale-adjusted title padding, not a fixed estimate. This keeps the longest word intact at intermediate text scales.

### 6. New feedback replaces older feedback

The newest journal message replaces the current and queued SnackBars. A persistent failure remains visible until dismissed unless newer feedback gives the user a more relevant next step.

## Risks / Trade-offs

- **The audit can surface large gaps.** A gap that changes an approved layout goes back to the owner as a reference update before it is fixed. Recording it is not enough.
- **The TalkBack walkthrough is manual.** Record its steps and results in the inventory so it can be repeated.

## Migration Plan

No data migration. Each fix can be reverted on its own.
