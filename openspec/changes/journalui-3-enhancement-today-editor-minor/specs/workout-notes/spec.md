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

#### Scenario: Planned target during rest
- **WHEN** a user starts rest with another planned set
- **THEN** the remaining time is the most prominent element, with the next target beside it labeled as planned
- **AND** the note stays editable

### Requirement: Uninterrupted typing
While the keyboard is open, Today SHALL keep the insertion point visible, collapse the training header to a single line and hide bottom navigation. The collapsed header SHALL keep Finish, the active exercise when present and, during rest, the remaining time and next target. Closing the keyboard SHALL restore the full layout without changing the session.

#### Scenario: Edit an earlier line during rest
- **WHEN** a user edits an earlier line during rest and an interpretation arrives
- **THEN** the insertion point and the note's scroll position are kept and no preview takes focus
- **AND** the collapsed header still shows the remaining time and next target
- **AND** closing the keyboard restores navigation without resetting the timer

### Requirement: Reachable session actions
With the keyboard closed, Today SHALL keep Finish in the header and Rest docked above the navigation bar, both reachable without scrolling past interpretations. Interpretation review, correction, retry and training context SHALL remain available in the editor.

#### Scenario: Long note with pending work
- **WHEN** a long note has both unsynced edits and pending interpretations
- **THEN** the user can reach Rest and Finish without scrolling through the interpretations
- **AND** the sync status and the interpretation status are shown separately
- **AND** Finish opens the timed confirmation with Continue workout as the default
