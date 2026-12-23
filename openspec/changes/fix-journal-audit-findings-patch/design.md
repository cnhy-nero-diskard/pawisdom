# Design

## Context

See `proposal.md` for motivation.

- `RoutineEditor` holds the pasted text and `rows`, the exercises. Only Review exercises connects the two, by rebuilding every row from the text with `routineRows`. Nothing records which line a row came from. Saved routines store `name`, `items` and `source`.
- `JournalHome` puts the journal in a nested `Navigator`, while `showJournalDialog` opens on the root navigator by default. `ModalRoute.isCurrentOf` in Today and in the shell therefore stays true behind such a dialog. `RestAnnouncementScope`, set by `JournalHome`, already tracks routes on the root navigator. The existing tests mount the journal in a single navigator, so they can't show the bug.
- `interpret` splits a line into `x` sequences (`_sequence`) and comma lists (`_repList`). A list replaces the numbers it covers whenever any other number is on the line, and the first token without a unit becomes the weight.

## Goals / Non-Goals

**Goals:**

- Routines saved before this change work without a migration.
- Lines that the PR reads correctly today keep their reading, except the unclear forms listed under Risks.
- No line that `main` reads correctly or questions becomes silently wrong, except the known limit listed under Risks.

**Non-Goals:**

- New stored fields.
- Repairing routines that already disagree with their text before someone opens them for editing. Today's routine chooser uses their stored exercises as before.
- Reading lines with several weights and reps, such as `60kg 10, 65kg 8`. They keep their review question.
- Restarting a running rest.

## Decisions

### Pair each exercise with its line in memory

The editor keeps a list of (line text, row) pairs in place of `rows`. One function in `lib/guidance.dart` takes the text and the previous pairs and returns the new pairs. Review and Save both call it, so the text and the exercises can't drift apart. Unchanged text returns the same rows.

- Lines are compared after removing bullets and numbers, as `routineRows` already does. Renumbering a list is not a change.
- Matching uses the longest common subsequence of old and new lines. Lines left over are then matched by equal text, which covers reordering. Taking the first equal line instead gives a removed duplicate's setup to the wrong exercise. Trimming only the common start and end fails when two places changed between reviews.
- A changed line is read again from its text, because its old name and station may no longer apply. The user loses the setup of that line only.

Storing the line in each item was the alternative. It adds a field that old routines lack, and it isn't needed once text and exercises always match.

### Pair saved routines by position

When a saved routine has as many lines as exercises, they pair by position. This keeps names the user changed by hand. Two older cases need more:

- With different counts, each exercise takes the first free line that names it, and the text is then read again with those pairs. The text wins, because it is what the user last wrote.
- With no text, the editor writes one line per exercise from its name, station and attachment. Reading an empty text would otherwise remove every exercise.

A routine with equal counts whose exercise differs from its line may have been renamed by hand or damaged by the bug. The two can't be told apart, so the exercise is kept as shown.

### Save reads the text first

Save stops with the existing messages when no line is left or an exercise has no name. It doesn't show new lines for review before saving, since the user has just typed them and the saved routine can be opened again.

### Use both route checks for the keyboard

`TodayEditor` and the shell's `resizeToAvoidBottomInset` require `ModalRoute.isCurrentOf(context) ?? true` and `RestAnnouncementScope.visibleOf(context)`. `RestTimer` already combines the two. Opening these dialogs on the nested navigator was the alternative, but it would leave the rest of the app reachable around them and change Back handling. The shared test harness gets the nested navigator of `JournalHome`, so later tests see the shipped structure.

### Accept a comma list only beside a clear weight

The audit suggested ignoring a list when the text before it ends in `x`, or in a digit and a comma. Compared line by line with the PR, that rule loses readings that are right today: `Row 40.5, 10, 10, 8`, and any exercise whose name ends in x, such as `Box 10,10,8 40kg`. It also leaves `Row 12,5 10rps` recorded as 12 and 5 without a question. These rules replace it:

1. A list is ignored when it starts inside an `x` sequence, or follows a whole number and a comma. Its numbers are then read one by one, as on `main`, which keeps the review question. A decimal such as `40.5` can't be a rep count, so a list after it is accepted.
2. A list is used only if another number can be the weight. A number with a weight unit always can. Without one, a number with `rps` or a unit of time can't, and neither can a whole number that follows the list and a comma, because it may continue the list.
3. A list never becomes the weight. Lists take the reps before the other bare numbers are assigned.
4. A list does not include a number followed by a unit of time.
5. A whole number without a unit can't be the weight of a list after it when another word or sign stands between them, as in `Leg press 45 degree 100, 10rps`. It belongs to the exercise's name. Only punctuation, `x`, `for`, `each`, `per side` and similar, and written-out units may stand there.

Rule 5 lists the words that are allowed, not the ones that occur in names. A word missing from the list then costs a question and not a wrong record.

These rules were tried outside the repository. Over the audit's 4,032 generated lines they gave the same totals as the audit's own trial. The second set has 69,300 lines and adds rest times, decimals, names ending in x and weights after the reps. It was scored against the intended reading:

| Version | Right | Questioned | Silently wrong |
| --- | --- | --- | --- |
| `main` | 19,250 | 39,650 | 10,400 |
| PR head | 40,290 | 17,825 | 11,185 |
| Audit's rule | 35,448 | 22,670 | 11,182 |
| These rules | 42,285 | 17,485 | 9,530 |

None of these lines that is right or questioned on `main` became silently wrong, so `main` misreads the remaining lines silently too. Examples are `Row 40kg x 10rps, 90s rest`, and a rest time in minutes, which turns the whole line into an activity without sets. They are outside this change. No exercise name in this set contains a number, so it doesn't test rule 5, which was added later and doesn't change these totals.

Rule 5 was scored on 2,304 lines whose name has a number followed by a word or sign, such as `45 degree`, `45°`, `2 arm` and `21s`. All of them have a weight without a unit:

| Version | Questioned | Silently wrong |
| --- | --- | --- |
| `main` | 2,208 | 96 |
| Rules 1 to 4 | 1,872 | 432 |
| Rules 1 to 5 | 2,208 | 96 |

The 96 lines join weight and reps with an `x`, as in `Row 2 arm 40 x 10`, and `main` misreads them too.

## Risks / Trade-offs

- [`Row 10,10,8rps, 40` is read as 40 kg on the PR and gets a review question again, the only form that does] → The same form also writes `60, 8rps, 65`, where 65 is not the weight of the first set. A question is safer than a wrong record. `Row 10,10,8rps, 40kg` stays clear.
- [Correcting a typo in a line resets that exercise's setup] → This is specified, and only that line is affected.
- [Matching compares every old line with every new one] → Routines have tens of lines, and it runs only on Review, Save and opening.
- [Approved pictures might change] → No layout changes are planned. The golden tests are skipped on macOS, so they have to run on Linux.
- [685 of the 69,300 lines are questioned on the PR and silently wrong again, as on `main`] → All of them join weights and reps, or a list and the next number, with an `x`. `Row 20 x 25 x 10, 8rps` has the same form as `Row 20 x 25 x 30, 8rps`, which has to be read without a question, so the form alone can't tell them apart.
- [Known limit: a number that ends the exercise's name is still taken as the weight when the real weight has no unit and a comma follows it. `Leg press 45 100, 10rps` is recorded as 45 × 100 and 45 × 10 without a question] → `main` asks to review the 100. The PR stopped asking in `12a580c`, before this change. The line has the same form as `Row 40 10, 8rps`, where 40 is the weight. Judging by the size of the numbers was tried. It caught 130 of 192 such lines but questioned correct ones such as `Lateral raise 5 20, 10rps`. With a unit, as in `Leg press 45 100kg, 10rps`, the app reads 100 kg and asks to review the 45.
- [A comment between the weight and the reps, as in `Row 40 easy 10, 8rps`, is read on the PR and gets a review question again, as on `main`] → The app can't tell a comment from a word of the name. `Row 40kg easy 10, 8rps` stays clear.

## Migration Plan

No data migration. Reverting the code restores the old behavior, and routines saved in the meantime stay readable.
