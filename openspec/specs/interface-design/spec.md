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
