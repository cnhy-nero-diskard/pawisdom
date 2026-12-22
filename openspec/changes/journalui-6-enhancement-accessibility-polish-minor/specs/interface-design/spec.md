# Spec Delta

## ADDED Requirements

### Requirement: Accessible screens
Every Pawisdom screen SHALL keep its essential text and actions reachable without clipping or overlap at 320 dp width and 200% text scale. Screen readers SHALL read each screen in a logical order with the selected destination and control states, and chart and status meaning SHALL be available without color or sight. Changing values SHALL NOT be announced on every update.

#### Scenario: Large type in a dialog
- **WHEN** a user edits a long equipment name with the keyboard open at 320 dp width and 200% text scale
- **THEN** the focused field, its errors and both the cancel and save actions remain reachable without clipping or overlap

#### Scenario: Rest with a screen reader
- **WHEN** a screen reader user starts rest
- **THEN** the remaining time can be read on demand and is not announced every second
- **AND** completion is announced once

#### Scenario: Finish with a screen reader
- **WHEN** a screen reader user taps Finish
- **THEN** the confirmation countdown lasts 30 seconds instead of 5, so there is time to hear it and reach either action
- **AND** the workout continues unchanged when the countdown ends

#### Scenario: Motion turned off during a workout
- **WHEN** system animations are turned off and the user starts rest, opens the keyboard and switches destinations
- **THEN** each layout change is immediate and the remaining rest time still updates

### Requirement: Understandable feedback
Pawisdom SHALL tell loading, empty, saving, success, offline, permission denied and failure states apart wherever they occur. A failure SHALL name the affected action and the available recovery without exposing keys or tokens. Feedback that needs a decision SHALL stay available until resolved or dismissed, except existing timed confirmations.

#### Scenario: Mixed import
- **WHEN** an import preview contains valid, duplicate and invalid readings
- **THEN** each row states its status in words with any problem, and the save action states how many valid new readings it will save

#### Scenario: Finish while offline
- **WHEN** a user finishes a workout without connectivity
- **THEN** the feedback says the workout is saved on the device and waiting to sync, in words that differ from a failure
