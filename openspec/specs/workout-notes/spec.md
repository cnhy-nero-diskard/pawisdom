# workout-notes Specification

## Purpose

Let the user train from a freeform note and record what they did and how they felt with minimal interaction between sets.

## Requirements

### Requirement: Freeform workout session

The app SHALL let the user start or resume a workout note and finish it from the same editor. The user SHALL be able to log an exercise and its completed sets in one line, with or without a routine attached.

#### Scenario: Log an exercise after all sets

- **WHEN** the user finishes a plated seated row and writes its name, weights, and reps in a blank workout note
- **THEN** the line is retained in the note as the record of the exercise
- **AND** the user can continue typing or finish the session from the editor

### Requirement: Draft and session persistence

The app SHALL save draft and finished notes to the user's account and retain edits made offline on the device for synchronization when connectivity returns. Annotation status SHALL be independent of saving a note.

#### Scenario: Finish a workout with poor connectivity

- **WHEN** a signed-in user loses connectivity after opening a workout and finishes it while interpretation is pending
- **THEN** the note remains available after reopening the app
- **AND** the saved note syncs after connectivity returns
- **AND** the pending interpretation is visible and can complete independently

### Requirement: Configurable rest timer

The app SHALL provide a rest timer in the workout note with a user-configurable duration. The duration control SHALL offer common durations as single-tap presets, the shortest being 40 seconds, and SHALL accept a custom duration. A rest action SHALL start the countdown on the device and surface the next set target when one exists. The timer SHALL resume its displayed state from its deadline after the app is backgrounded. A completed rest SHALL be announced once by a small notice in the header.

#### Scenario: Rest between sets

- **WHEN** the user taps Rest after a set
- **THEN** the countdown starts immediately and the next planned target is visible when available
- **AND** the completed weight and reps remain open until the user records them in the note

#### Scenario: Return after the timer expires

- **WHEN** the phone is locked during rest and the deadline passes
- **THEN** the app restores the completed timer state on return and announces the rest if it finished recently
- **AND** the notice leaves by itself after about 4 seconds without moving the note
- **AND** the user receives the local completion alert when the device allows it

#### Scenario: Choose a preset duration

- **WHEN** the user opens the rest duration and taps 2:00
- **THEN** the duration is saved and the chooser closes without the keyboard opening
- **AND** a rest already running is adjusted to the new duration

#### Scenario: A rest completes in the app

- **WHEN** a rest completes while the app is open, whether or not the user is typing
- **THEN** a small notice appears in the header's top line and leaves by itself after about 4 seconds
- **AND** Rest can be started again, the note stays in place when the notice leaves, and no set is recorded

### Requirement: Training and recovery context

The app SHALL accept optional effort, before- and after-exercise heart rate as a zone label or BPM, and free-text notes before or after a workout. The user SHALL be able to attach a later soreness or recovery note to the original session.

#### Scenario: Record a quick exercise observation

- **WHEN** the user enters an effort label and the before and after heart-rate readings for an exercise
- **THEN** the app shows the effort and preserves the reported readings with their timing and representation

#### Scenario: Record next-day soreness

- **WHEN** the user attaches a soreness note to yesterday's workout
- **THEN** the app displays it with its own date and the linked workout

### Requirement: Manual cardio and sport activity

The app SHALL accept manually logged cardio and sport activity in a freeform note, including activities in a lifting session and standalone activities.

#### Scenario: Log a warm-up and a sport session

- **WHEN** the user logs a `20 min elliptical warm-up` in a workout and `pickleball 75 min` on another day
- **THEN** the app retains the elliptical entry with the workout and shows pickleball as a standalone activity
- **AND** both entries display their reported duration

### Requirement: Confirmed workout finish

Finish SHALL finish a workout only after the user explicitly confirms within a visible countdown, 5 seconds by default. Continue workout SHALL be the default action. Any outcome other than explicit confirmation SHALL keep the workout, with its note, routine, rest timer and pending interpretations, unchanged.

#### Scenario: Confirm within the countdown

- **WHEN** the user taps Finish and then taps Finish workout before the countdown ends
- **THEN** the workout is saved as a finished session once
- **AND** the editor starts a new, empty workout

#### Scenario: Countdown expires

- **WHEN** the user taps Finish and does nothing until the countdown ends
- **THEN** the confirmation closes
- **AND** the workout is not finished
- **AND** the note text, routine, active exercise and rest timer are unchanged

#### Scenario: Continue workout

- **WHEN** the user taps Finish and then taps Continue workout
- **THEN** the confirmation closes and the workout is not finished

#### Scenario: Dismiss or go back

- **WHEN** the user taps outside the confirmation or presses Back while it is open
- **THEN** the confirmation closes and the workout is not finished

#### Scenario: Leave the app

- **WHEN** the app is sent to the background while the confirmation is open
- **THEN** the confirmation is cancelled
- **AND** after returning to the app the workout is not finished and its state is unchanged

#### Scenario: Rapid repeated taps

- **WHEN** the user taps Finish several times in quick succession, or taps Finish workout more than once
- **THEN** at most one confirmation is shown
- **AND** at most one finished session is saved

#### Scenario: Manual activity

- **WHEN** the note holds only a standalone activity such as `pickleball 75 min` and the user taps Finish
- **THEN** the same confirmation is required before the activity is saved

### Requirement: Adaptive workout editor

Today SHALL show an editable workout note without requiring a routine. In a guided session, the active exercise, its next target or missing evidence, and any pending target proposal with its reason SHALL appear above the note. The routine list and supporting evidence SHALL be available on demand and SHALL NOT push the note or the active exercise off the first screen.

#### Scenario: Write without choosing a routine

- **WHEN** a user opens Today with a blank workout
- **THEN** the note is visible and accepts typing without a start action or routine selection
- **AND** the user can choose a routine later without replacing the text

#### Scenario: Use a long routine

- **WHEN** a user selects an exercise from a routine longer than the screen
- **THEN** the active exercise, its next target or missing evidence, and any pending proposal with its reason appear above the note
- **AND** the other exercises, swaps, previous sets and starting targets remain reachable

#### Scenario: See the whole plan

- **WHEN** an exercise has planned targets and no rest is running
- **THEN** each planned set appears with its weight and reps, and the current set is marked
- **AND** a plan too long for the screen keeps the current set in view

#### Scenario: Space around the first line

- **WHEN** the note is blank or holds one line
- **THEN** the caret and the first line do not overlap the note's title

#### Scenario: Planned target during rest

- **WHEN** a user starts rest with another planned set
- **THEN** the remaining time is the most prominent element, with the next target beside it labeled as planned
- **AND** the note stays editable
- **AND** at the default text size, starting or ending rest does not move the note

### Requirement: Uninterrupted typing

While the keyboard is open, Today SHALL keep the insertion point visible, collapse the training header to a single line and hide bottom navigation. The collapsed header SHALL keep Finish, the active exercise when present and, during rest, the remaining time and next target. Closing the keyboard SHALL restore the full layout without changing the session.

#### Scenario: Edit an earlier line during rest

- **WHEN** a user edits an earlier line during rest and an interpretation arrives
- **THEN** the insertion point and the note's scroll position are kept and no preview takes focus
- **AND** the collapsed header still shows the remaining time and next target
- **AND** closing the keyboard restores navigation without resetting the timer

### Requirement: Smooth keyboard transitions

Today SHALL animate between its typing and full layouts as the keyboard opens and closes, unless system animations are off. The editor SHALL NOT rebuild for each frame of the keyboard's movement. Closing a dialog or sheet SHALL NOT open a keyboard that was closed when it opened.

#### Scenario: Keyboard opens over a long page

- **WHEN** a user taps the note and the keyboard slides in
- **THEN** the ruled page shortens gradually and the written lines keep their spacing
- **AND** with system animations off, the page changes size without an animation

#### Scenario: Close a sheet with the keyboard down

- **WHEN** a user closes the keyboard, opens the rest duration and picks a preset
- **THEN** the sheet closes and the keyboard stays closed

### Requirement: Reachable session actions

With the keyboard closed, Today SHALL keep Finish in the header and Rest docked above the navigation bar, both reachable without scrolling past interpretations. Interpretation review, correction, retry and training context SHALL remain available in the editor.

#### Scenario: Long note with pending work

- **WHEN** a long note has both unsynced edits and pending interpretations
- **THEN** the user can reach Rest and Finish without scrolling through the interpretations
- **AND** the sync status and the interpretation status are shown separately
- **AND** Finish opens the timed confirmation with Continue workout as the default

### Requirement: Steady note tools

Training context and the sync status SHALL keep a fixed position while the note grows. The sync status SHALL appear only when a save stays unsynced, and SHALL NOT move other content. Each interpretation SHALL identify the note line it was read from, SHALL NOT show values while that line is still being read, and SHALL show at most one question at a time.

#### Scenario: Type while online

- **WHEN** a user types and each edit syncs within a few seconds
- **THEN** no sync status appears
- **AND** Training context stays where it was as lines are added

#### Scenario: Match an interpretation to its line

- **WHEN** a note has several lines with interpretations
- **THEN** each interpretation shows the number of its line
- **AND** a line without a recognized exercise shows its own text

#### Scenario: Identify a reviewed interpretation

- **WHEN** a line's interpretation has been reviewed
- **THEN** its reviewed state is available to screen readers along with the line number and source

#### Scenario: Several fields need review

- **WHEN** an interpretation has more than one field to review
- **THEN** it shows the first question and how many more there are
- **AND** tapping the question opens the correction
