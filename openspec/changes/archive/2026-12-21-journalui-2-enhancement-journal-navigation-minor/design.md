# Design

## Context

How the current code is built:

- **Shell.** `JournalHome` (`lib/main.dart`) shows `LiveNote` and `History` in an `IndexedStack`, keyed by account and connection generation. It owns the connected-workout refresh on History entry and on resume. Its app bar holds up to seven actions, plus a leading update menu.
- **History and Progress.** `History` returns "No finished workouts yet." before it builds its Timeline/Progress segmented control, so an empty account never reaches Progress. `HistoryProgress` lists every weigh-in before lifting progress.
- **Updater.** `UpdateSettings` is both the settings menu and the update presenter: it calls `UpdateState.present` when its route is current, and while a download runs it becomes the cancel button. The same widget appears in the pre-login screens.
- **Workout guard.** `LiveNote` registers the workout guard (`updates.workout`) that holds update prompts back during a workout.
- **Routines.** `RoutineEditor` only chooses a routine: saving returns it to `LiveNote` with "Save and use routine".

## Goals / Non-Goals

**Goals**

- Each former app-bar action is reachable from Profile before it is removed from the app bar.
- Workout state, the updater guard and listeners survive navigation.

**Non-Goals**

- Redesigning screens reached from Profile. `journalui-5` does that; this change moves their entry points.
- Restyling History and Progress content. `journalui-4` does that; this change only splits them into separate destinations.
- Search in History.

## Decisions

### 1. Keep the four destinations in one `IndexedStack`

Today stays mounted. When the user leaves Today, release its focus so the hidden editor does not block update prompts or hold the keyboard. Keep the shell key on account and connection generation, so changing either disposes all destinations and their detail routes.

**Alternatives considered.**

- A route per tab, or `StatefulShellRoute`, tears down `LiveNote`'s listeners. That would temporarily remove the workout guard and risk the composing text.
- A router package adds a dependency without solving that.

### 2. One shared record read

Lift the sorted, filtered session snapshot out of `History` into one source that the shell owns, and have History and Progress read from it. The source keeps:

- removal filtering
- newest-first date order
- undated records ordered by batch and source order
- pending-write metadata

Connected refresh stays tied to History entry and resume, because Progress shows only weigh-ins and annotated lifting results, never connected workouts.

**Alternative considered.** Separate streams per destination would double reads and let History and Progress disagree.

### 3. Profile contents

Profile is a list in three groups (board 03). Each entry pushes the existing screen.

`RoutineEditor` gains a browse mode for Profile. It reviews and saves routines to the library and has no action that returns a routine to Today. Reviewing a loaded routine's changed source keeps its original document as the save target; **New routine** clears the loaded routine and editor contents before composing a separate one. Applying a routine stays in Today, through Choose routine.

Account and project shows the connected project ID when a connection session exists, then Sign out and Disconnect project as separate actions. Disconnect keeps its existing confirmation.

### 4. Split update presentation from the settings entry

Split `UpdateSettings` into three parts:

| Part | Where it lives | What it does |
| --- | --- | --- |
| `UpdatePresenter` | Mounted once in the shell, above the destinations | Calls `present` while the shell route is current, so prompts appear on any destination, subject to the existing `safe` checks |
| App updates screen | Profile | Check for updates, View update details and Resume update |
| Transfer indicator | Every destination header | Shown only while a download or install is active: progress and cancel |

Pre-login screens keep `UpdateSettings` unchanged.

**Alternative considered.** Keeping the update menu in every destination header brings back the crowding this change removes.

## Risks / Trade-offs

- **Four tabs leave less room for labels.** Test 320 dp at 200% text, and allow labels to wrap and the bar to grow.
- **A controller could get stranded during the move.** Move each entry point together with its screen, and test that every former app-bar action is reachable before deleting the old button.
- **The updater could regress.** Keep the existing updater tests and add cross-destination tests before removing the leading menu.

## Migration Plan

This changes presentation only, so no data migration is needed. Roll back by restoring the two-tab shell and its app bar together, so no action is lost.
