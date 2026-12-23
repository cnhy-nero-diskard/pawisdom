# Proposal

## Why

An audit of PR #56 found three bugs that lose or misstate what the user entered. A saved routine can drop its setup or disagree with its own text, closing a dialog on Today reopens a keyboard the user had closed, and some workout lines with commas are recorded with the wrong weight or reps and no question.

There is no source issue. The change belongs on the branch of PR #56, after the archived `fix-review-followups-patch`, which introduced part of the comma reading.

## What Changes

- Saving a routine reads its text again, so the saved exercises always match the saved text. Saving no longer depends on Review exercises.
- Reviewing or saving an edited routine keeps the name, station, attachment and movement of every exercise whose line is unchanged. A changed line is read again from its text.
- Opening a saved routine whose exercises and text already disagree, or whose text is empty, brings the two back in step in the editor.
- A keyboard the user closed stays closed after Training context, Finish, Starting targets, Swap and other full-screen dialogs on Today, and Today keeps its size while a dialog's own keyboard is open.
- A comma-separated list is read as reps only when the line shows which number is the weight. It is never the weight itself, a rest time beside it is neither weight nor reps, and an unclear line keeps its review question.
- A number inside an exercise's name, such as the 45 in `Leg press 45 degree 100, 10rps`, is not read as the weight of the list after it. The line gets its review question back.
- The empty Progress page says that a set needs a station to appear there, besides a weight and reps. Its old text left out the station, so following it could leave the page empty.
- Two long requirements move details from their text into their scenarios, so that strict validation passes. The behavior stays the same.

Restarting a running rest is not part of this change. On 2026-12-23 the owner decided that the Rest button stays hidden while a rest is running.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `training-guidance`: add a requirement that a routine's exercises follow its text and keep the setup chosen for unchanged lines.
- `workout-interpretation`: add requirements for comma-separated lists that stand beside other numbers, and for numbers inside exercise names. Shorten the text of Reviewed historical note import.
- `workout-notes`: shorten the text of Configurable rest timer.

The keyboard fix needs no delta. `workout-notes` already says that closing a dialog or sheet does not open a keyboard that was closed. The Progress text needs none either. `journal-navigation` already says that each destination explains its own empty state.

## Impact

- `lib/routine.dart` and `lib/guidance.dart` for routines
- `lib/today_editor.dart` and `lib/journal_shell.dart` for the keyboard
- `lib/interpretation.dart` for comma lists
- `lib/history.dart` for the empty Progress page, and its two approved pictures
- The matching Flutter tests and the shared journal test harness

Stored data keeps its format. No dependency or native code changes.
