# Spec Delta

## MODIFIED Requirements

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
