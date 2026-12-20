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
- Changes to the logging grammar, progression or models.

## Decisions

### 1. One editor adapts to four contexts

Keep one note controller, focus node, session ID and timer. Lay them out with a scroll view whose header collapses according to available height and `MediaQuery.viewInsets`.

**Alternative considered.** A separate editor for typing could reset composing text or the timer state.

| Context | Header | Writing area and actions |
| --- | --- | --- |
| Freeform | Wordmark, Choose routine, Finish | Ruled note immediately visible; Rest docked above the navigation bar |
| Guided | Routine picker, active exercise, next target or missing evidence, pending proposal with reason and its actions | Note below; routine list and evidence behind labeled sections |
| Resting | Next target, labeled as planned, with the remaining time on a mint fill; Hard after a set; revision proposal when present | Note stays editable; rest duration and alert settings reachable |
| Typing | One line: active exercise, remaining time and next target during rest, Finish | Navigation and Rest hidden; insertion point kept above the keyboard |

Typing takes layout priority. On short screens the guided header scrolls away before the note does.

### 2. The timer keeps its identity across layouts

The rest timer moves between the header and the dock. Give it a stable key, or lift its state, so moving it never creates a new instance. A new instance would briefly report an unknown status, which holds back updates, and would re-read the native timer.

**Alternative considered.** Two timer widgets, one per layout, would double the native reads and status reports.

### 3. What stays visible and what collapses

`training-guidance` requires the proposal and its reason to be visible when an exercise opens, and the next target to be visible during rest. Those stay in the header.

| Stays visible | Behind labeled sections |
| --- | --- |
| Active exercise | Routine list |
| Next target, or missing evidence | Last time detail and context |
| Pending proposal with its reason, Accept target and Repeat last time | Swap exercise |
| Hard, during rest | Enter starting targets once the plan exists |
| Revision proposal | Plan summary |

**Alternative considered.** Collapsing proposals as well would make an increase easy to miss and would break `training-guidance`.

### 4. Interpretations stay below the note

Interpretation tiles stay inline below the note, tied to line revisions. Each shows its unresolved fields, the model that produced it, Correct and Retry. Sync status stays separate from interpretation status. Asynchronous updates never move focus.

Personal shorthand stays reachable from Today through an overflow on the interpretations section, and also from Profile.

### 5. Finish moves to the header

Finish moves to the header in every context. The confirmation keeps its 5-second default, Continue workout as the default action, its cancel paths and its single-save guard. Only its look changes.

### 6. Rest is unavailable while typing

When the keyboard is open, Rest is not shown, which matches board 02. Starting rest after writing a line takes closing the keyboard first.

**Alternative considered.** A Rest button in the collapsed header would crowd one line at 320 dp. Revisit this if owner testing shows the extra step hurts.

## Risks / Trade-offs

- **Collapsed sections can hide guidance.** Proposals and the next target stay visible. Test with missing history, a long routine and a busy station.
- **The keyboard can hide the line being typed.** Keep the insertion point visible and test at 200% text and on short screens.
- **The timer could restart when the layout changes.** Test keyboard open and close during rest, and check the native read count.

## Migration Plan

This changes presentation only. Existing drafts, timer deadlines and pending writes load unchanged. Roll back by restoring the previous `LiveNote` layout.
