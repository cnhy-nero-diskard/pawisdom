# Spec Delta

## ADDED Requirements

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

## MODIFIED Requirements

### Requirement: Configurable rest timer

The app SHALL provide a rest timer in the workout note with a user-configurable duration. The duration control SHALL offer common durations as single-tap presets, the shortest being 40 seconds, and SHALL accept a custom duration. A rest action SHALL start the countdown on the device and surface the next set target when one exists. The timer SHALL resume its displayed state from its deadline after the app is backgrounded. A completed rest SHALL be announced once by a small notice in the header that leaves after a few seconds without moving the note.

#### Scenario: Rest between sets

- **WHEN** the user taps Rest after a set
- **THEN** the countdown starts immediately and the next planned target is visible when available
- **AND** the completed weight and reps remain open until the user records them in the note

#### Scenario: Return after the timer expires

- **WHEN** the phone is locked during rest and the deadline passes
- **THEN** the app restores the completed timer state on return and announces the rest if it finished recently
- **AND** the user receives the local completion alert when the device allows it

#### Scenario: Choose a preset duration

- **WHEN** the user opens the rest duration and taps 2:00
- **THEN** the duration is saved and the chooser closes without the keyboard opening
- **AND** a rest already running is adjusted to the new duration

#### Scenario: A rest completes in the app

- **WHEN** a rest completes while the app is open, whether or not the user is typing
- **THEN** a small notice appears in the header's top line and leaves by itself after about 4 seconds
- **AND** Rest can be started again, the note stays in place when the notice leaves, and no set is recorded
