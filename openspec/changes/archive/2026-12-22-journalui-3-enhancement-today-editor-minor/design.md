# Design

## Context

`LiveNote` (`lib/live_note.dart`) renders one `ListView` in this order:

1. routine picker
2. exercise chips and Next
3. Swap exercise
4. `PlanPanel`
5. `RestTimer`
6. the note field
7. observations and Add training context
8. every interpretation tile
9. Personal shorthand
10. sync status
11. Finish

`PlanPanel` shows Last time, the proposal reason, Accept target, Repeat last time or Enter starting targets, the plan and current set, and during rest Hard and Accept revision.

`RestTimer` is keyed by session ID. Each new instance reports an unknown status to the updater and re-reads the native timer. `LiveNote` owns the note controller, the session ID, interpretation subscriptions and the updater's workout guard.

## Goals / Non-Goals

**Goals**

- During training, the lifter sees the next set and the note without scrolling, and can rest or finish with one tap.
- `training-guidance` keeps working as specified.

**Non-Goals**

- New timer controls such as +15s or End rest, even though board 02 shows them.
- Custom keyboards.
- Changes to progression or models, or to the logging grammar beyond comma-separated rep lists.

## Decisions

### 1. One editor adapts to four contexts

Keep one note controller, focus node, session ID and timer. Lay them out with a scroll view whose header collapses according to available height and `MediaQuery.viewInsets`.

**Alternative considered.** A separate editor for typing could reset composing text or the timer state.

| Context | Header | Writing area and actions |
| --- | --- | --- |
| Freeform | Wordmark, Choose routine, Finish | Ruled note immediately visible; one bar with Training context and Rest above the navigation bar |
| Guided | Routine position, Next and Finish on the top line; active exercise, setup, and either set cells, a pending proposal with its reason and actions, or missing evidence | Note below; routine list and exercise menu on demand |
| Resting | The countdown replaces the set cells at the same height, beside the next target labeled as planned; Last set was hard; rest length; revision proposal when present | Note stays editable and in place; alert settings reachable |
| Typing | One line: active exercise or wordmark, remaining time and next target during rest, Finish | Navigation and Rest hidden; the note bar rides above the keyboard; insertion point kept above both |

Typing takes layout priority. On short screens the guided header scrolls away before the note does.

### 2. The timer keeps its identity across layouts

The rest timer moves between the header and the dock. Give it a stable key, or lift its state, so moving it never creates a new instance. A new instance would briefly report an unknown status, which holds back updates, and would re-read the native timer.

**Alternative considered.** Two timer widgets, one per layout, would double the native reads and status reports.

### 3. What stays visible and what collapses

`training-guidance` requires the proposal and its reason to be visible when an exercise opens, and the next target to be visible during rest. Those stay in the header.

| Stays visible | Behind labeled sections |
| --- | --- |
| Active exercise | Routine list and Change routine |
| Every planned set as a cell, or missing evidence | Last time detail and context |
| Pending proposal with its reason, Accept target and Repeat last time | Swap exercise |
| Last set was hard, after a set | Enter starting targets once the plan exists |
| Revision proposal | |

**Alternative considered.** Collapsing proposals as well would make an increase easy to miss and would break `training-guidance`.

### 4. Interpretations stay below the note

Interpretation tiles stay inline below the note, tied to line revisions. Each shows its unresolved fields, the model that produced it, Correct and Retry. Sync status stays separate from interpretation status. Asynchronous updates never move focus.

The section is titled **Read from your note** and appears only when the note has something to read. Each row names the line it came from, such as "Line 2". A line without a recognized exercise shows its own text. The semantics label also announces when a line has been reviewed. On the phone, a bare "Interpretations" label above a repeated exercise name did not read as connected to the note.

Personal shorthand is a labeled **Shorthand** button in that section's heading, and also stays in Profile. It replaces an unlabeled overflow menu that held one item.

A row shows no values while its line is still being read, because the first local guess can be wrong. It shows one question at a time, with a count of the rest, and tapping it opens the correction. Questions stay visible because sets that need review don't feed progression.

### 5. Finish moves to the header

Finish moves to the header in every context. The confirmation keeps its 5-second default, Continue workout as the default action, its cancel paths and its single-save guard. Only its look changes.

Finish is a filled ivory button at the same place in every context. Mint stays reserved for rest, selection and progress. An empty note shows it outlined and disabled. The timed confirmation still guards against an accidental tap.

### 6. Rest is unavailable while typing

When the keyboard is open, Rest is not shown, which matches board 02. Starting rest after writing a line takes closing the keyboard first.

**Alternative considered.** A Rest button in the collapsed header would crowd one line at 320 dp. Revisit this if owner testing shows the extra step hurts.

### 7. A fixed bar holds what must not move

Training context and the sync status leave the scrolling content for a bar of fixed height, the note bar. It holds Rest on the same line, and rides above the keyboard while typing, when Rest hides. With large text, Rest gets its own line. Adding lines, a warning or an interpretation never moves it.

The sync status appears after a save has waited 4 seconds since the last edit, then stays until it syncs. Every keystroke is briefly unsynced, so showing the raw flag made the warning flash and pushed the content down. It fades in its own slot and reads as information, not a warning, because the note is already saved on the device.

**Alternative considered.** Removing the status would hide that an offline session has not reached the account.

### 8. The layout follows the keyboard without rebuilding

The shell keeps its navigation bar in place and lets the keyboard cover it, so `Scaffold` alone resizes the body. `TodayEditor` listens for window metrics and changes state only when the keyboard starts to open or close. One animation then collapses the training header and the Rest dock, and shortens the ruled page to four lines. The note field keeps its size and rules are drawn from the top, so lines hold still while the page changes height. With system animations off, the layout switches at once.

The keyboard counts as closing once it has dropped below half of its height, so the page grows while the keyboard leaves instead of afterwards.

While a dialog or sheet covers Today, the editor behind it doesn't resize for that dialog's keyboard. If the keyboard was closed when a sheet opened, closing the sheet doesn't reopen it.

**Alternative considered.** Reading `MediaQuery.viewInsets` in the editor rebuilt the shell, the note and every interpretation on each keyboard frame, and switched the whole layout on the first one.

### 9. Rest duration starts with presets

The duration control opens a sheet with 0:40, 1:00, 1:30, 2:00, 3:00 and 5:00. One tap saves and closes it. A field for any other duration from 1 to 3600 seconds stays below, and doesn't open the keyboard until it's tapped.

### 10. A finished rest shows a brief notice

"Rest complete" appears as a small pill in the header's top line for 4 seconds. It stands in for the wordmark or the routine position, or for the countdown while typing. That line has a fixed height, so the pill comes and goes without moving the note. The countdown panel folds away with a short animation when the rest ends.

Each rest is announced once, while the app is in front. A rest that finished in the background is announced on return, unless it ended more than 10 minutes ago. It never records a set.

The notice only hides itself. It doesn't clear the native timer, because that would also cancel a phone alert that Android is delivering late.

**Alternative considered.** Keeping the mint panel until it was dismissed made a passing event the largest thing on the screen and asked for a tap to remove it. The owner rejected it after using it on a phone.

### 11. One slot for the plan and the countdown

Set cells and the countdown share a slot of the same height in the header. Starting or ending rest swaps its content and leaves the note where it is. The countdown's fill drains as time passes.

Up to four sets fit across a phone. A longer plan scrolls sideways and keeps the current set in view. Sets with the same weight are written once, as in `10 kg × 12, 12, 13`, and a proposal highlights what changed since last time.

**Alternatives considered.** Keeping the wordmark above the exercise left the header tall and the target small. Moving the target onto the paper and the countdown into the Rest button gave the note more room but made the timer smaller. The owner compared all three and chose this one.

### 12. Commas separate reps only

A comma joins whole numbers into a rep list when the line also has another value to be the weight. It never joins weights: `12,5kg` may be a decimal, so it still asks for review. Reps without `rps` are still an inference to confirm, as with `10x10x8`.

## Risks / Trade-offs

- **Less common actions are one tap further away.** Swap exercise sits in the exercise menu. Revisit it if the owner swaps often.

- **Collapsed sections can hide guidance.** Proposals and the next target stay visible. Test with missing history, a long routine and a busy station.
- **The keyboard can hide the line being typed.** Keep the insertion point visible and test at 200% text and on short screens.
- **The timer could restart when the layout changes.** Test keyboard open and close during rest, and check the native read count.

## Migration Plan

This changes presentation only. Existing drafts, timer deadlines and pending writes load unchanged. Roll back by restoring the previous `LiveNote` layout.
