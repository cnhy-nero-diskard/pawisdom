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

Mark the rest countdown's text as not a live region, so the second-by-second changes stay silent. Expose the remaining time as its value, and announce completion once with `SemanticsService.announce`.

**Alternative considered.** Announcing every 10 seconds still interrupts the user's writing.

### 3. Motion pass

Route every custom transition through the shared motion helpers from `journalui-1`, which honour `MediaQuery.disableAnimations`. That covers the header collapse, destination switches, expanding sections, sheets and the chart. Progress indicators keep running because they convey state.

### 4. How the integration branch reaches `main`

Once all six changes are archived on `feat/enhancement-training-journal-ui-minor`, that branch opens one PR into `main`, merged with the `merge-pr` skill. Whether to release is decided at that time.

## Risks / Trade-offs

- **The audit can surface large gaps.** A gap that changes an approved layout goes back to the owner as a reference update before it is fixed. Recording it is not enough.
- **The TalkBack walkthrough is manual.** Record its steps and results in the inventory so it can be repeated.

## Migration Plan

No data migration. Each fix can be reverted on its own.
