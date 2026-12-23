# interface-design Specification

## Purpose

Give people a recognizable, readable training journal in light and dark environments through one shared appearance and set of accessible components.

## Requirements

### Requirement: Shared journal appearance
Pawisdom's Flutter screens, overlays and transient messages SHALL follow the system light or dark appearance. Light mode SHALL use forest green headers, warm ivory reading surfaces and mint emphasis. Dark mode SHALL carry the same roles onto dark surfaces with light text. Both SHALL set editorial section headings apart from sans-serif controls and bold training numbers.

#### Scenario: Theme changes during a workout
- **WHEN** the system switches to dark appearance while a workout is open
- **THEN** the editor, its controls and the next dialog use the dark palette
- **AND** the draft is kept and rest is not restarted

#### Scenario: No network at startup
- **WHEN** the app starts without network access
- **THEN** headings and training numbers render in the bundled journal typefaces

### Requirement: Accessible shared components
Pawisdom's shared controls SHALL provide a touch area of at least 48 by 48 dp, an accessible name and their selected, disabled or busy state. Text SHALL reach 4.5 to 1 contrast, and large text and essential graphics 3 to 1, in both appearances; disabled controls and decorative rules are exempt. Focus SHALL be visible, status SHALL not depend on color alone, and optional motion SHALL follow the system animation setting.

#### Scenario: Contrast in both appearances
- **WHEN** each shared component is rendered in light and dark appearance in each of its states
- **THEN** its text and essential graphics meet their contrast thresholds

#### Scenario: Keyboard focus in a dialog
- **WHEN** a user moves through a shared dialog with a hardware keyboard
- **THEN** the focused control is outlined and each action can be activated from the keyboard

#### Scenario: Status without color
- **WHEN** a shared notice reports success, a warning or an error
- **THEN** it states the status in words or with a labeled icon as well as by color

#### Scenario: Animations turned off
- **WHEN** system animations are turned off and a shared sheet or dialog opens
- **THEN** it appears without an animated transition

### Requirement: Accessible screens
Every Pawisdom screen SHALL keep its essential text and actions reachable without clipping or overlap at 320 dp width and 200% text scale. Screen readers SHALL read each screen in a logical order with the selected destination and control states, and chart and status meaning SHALL be available without color or sight. Changing values SHALL NOT be announced on every update. The system status bar SHALL stay readable above every screen.

#### Scenario: Large type in a dialog
- **WHEN** a user edits a long equipment name with the keyboard open at 320 dp width and 200% text scale
- **THEN** the focused field, its errors and both the cancel and save actions remain reachable without clipping or overlap

#### Scenario: Status bar above each destination
- **WHEN** a user opens Today, History, Progress or Profile in light or dark appearance, whichever page came before
- **THEN** the clock and status icons contrast with the page behind them

#### Scenario: Sections with a screen reader
- **WHEN** a screen reader user moves by headings through Profile or Routines
- **THEN** each section title is reached as a heading

#### Scenario: Rest with a screen reader
- **WHEN** a screen reader user starts rest
- **THEN** the remaining time can be read on demand and is not announced every second
- **AND** completion is announced once

#### Scenario: Rest ends while Today is covered
- **WHEN** a rest ends while Today is not selected or a dialog or page covers it
- **THEN** the hidden live region does not count as heard and the phone alert is not cancelled
- **AND** completion is announced once by the alert or when Today becomes current

#### Scenario: Rest alert access changes during a rest
- **WHEN** notification or exact-alarm access is allowed while a rest is running and the timer is read
- **THEN** its future deadline is scheduled with the newly available access
- **AND** the screen reader announcement reflects whether that alarm can speak on time

#### Scenario: Dialog titles at intermediate large text
- **WHEN** a long dialog title is shown at 150% or 180% text on a 320 dp screen
- **THEN** its words stay whole and the longest word fits the title's available width

#### Scenario: Finish with a screen reader
- **WHEN** a screen reader user taps Finish
- **THEN** the confirmation countdown lasts 30 seconds instead of 5, so there is time to hear it and reach either action
- **AND** the workout continues unchanged when the countdown ends

#### Scenario: Motion turned off during a workout
- **WHEN** system animations are turned off and the user starts rest, opens the keyboard and switches destinations
- **THEN** each layout change is immediate and the remaining rest time still updates

### Requirement: Understandable feedback
Pawisdom SHALL tell loading, empty, saving, success, offline, permission denied and failure states apart wherever they occur. A failure SHALL name the affected action and the available recovery without exposing keys or tokens. Feedback that needs a decision SHALL stay available until resolved or dismissed, except when newer feedback replaces it and for existing timed confirmations.

#### Scenario: Mixed import
- **WHEN** an import preview contains valid, duplicate and invalid readings
- **THEN** each row states its status in words with any problem, and the save action states how many valid new readings it will save

#### Scenario: Finish while offline
- **WHEN** a user finishes a workout without connectivity
- **THEN** the feedback says the workout is saved on the device and waiting to sync, in words that differ from a failure

#### Scenario: New feedback replaces an old message
- **WHEN** new feedback appears while a failure message is showing
- **THEN** the new message is shown without requiring the old message to be closed
