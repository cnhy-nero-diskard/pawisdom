# fitness-history Specification

## Purpose

Give the user a shared history for workouts, sport, body weight, and recovery, with meaningful lifting comparisons for each setup.

## Requirements

### Requirement: Fitness timeline and record detail

The app SHALL offer a fitness timeline from the main screen. It SHALL show completed workout notes, standalone activities, imported workouts, weigh-ins, and recovery notes with their dates and sources when known. A workout detail SHALL retain its original note when available and its recorded context.

#### Scenario: Review a mixed week of activity

- **WHEN** a week includes a completed lifting note, an imported pickleball session, an Arboleaf weigh-in, and a recovery note
- **THEN** the user can find each entry in the timeline and identify its source
- **AND** opening the linked lifting session shows the original note and the recovery observation

#### Scenario: Review an undated workout

- **WHEN** the user approves a historical session with no confirmed date
- **THEN** it remains accessible with an undated label and its source order

### Requirement: Comparable lifting progress

The app SHALL show completed loads, reps, and available effort across comparable sessions for an exercise. Progress comparisons SHALL use a compatible station and setup with known units and explicit or resolved values. The app SHALL show which recorded results support the comparison.

#### Scenario: Show a rep improvement on the same setup

- **WHEN** two dated sessions on the same cable tower and attachment show different rep counts at the same weight
- **THEN** progress shows both results and the rep change at that weight
- **AND** a session from a different or unresolved tower remains visible in its own workout detail

### Requirement: Body-weight history

The app SHALL show a body-weight trend from dated weigh-ins and let the user inspect the measurement and its original unit.

#### Scenario: View weigh-ins with mixed units

- **WHEN** the body-weight timeline contains confirmed measurements in kg and lb
- **THEN** the trend uses a consistent display unit
- **AND** each reading retains its original reported value and unit in detail

### Requirement: Private account history

The app SHALL keep fitness records and their source notes private to the account that owns them.

#### Scenario: Open history from another account

- **WHEN** another account signs in on the same device
- **THEN** the history shows only the signed-in account's records, including when the device is offline

### Requirement: Grouped timeline with read states

History SHALL group dated entries under day headings, newest first, and list undated entries after them in source order. Each entry SHALL show its title, source and whether it is waiting to sync. Loading, an empty history and a failed read SHALL be shown differently, and a failed read SHALL offer retry.

#### Scenario: Entries on several days

- **WHEN** the timeline has entries on three different days
- **THEN** each day has a heading and its entries show their title, source and sync state

#### Scenario: History unavailable

- **WHEN** loading History fails before any records appear
- **THEN** the user sees an explanation and a retry action that differ from the empty timeline

### Requirement: Readable progress overview

Progress SHALL show the latest body weight and a trend with labeled axes before lifting progress. Individual weigh-ins SHALL be available on demand rather than listed ahead of lifting results. Lifting progress SHALL group comparable results by exercise and setup, each expandable to its dated results. The trend SHALL be available as text to screen readers.

#### Scenario: Many weigh-ins

- **WHEN** an account has many weigh-ins and lifting results
- **THEN** lifting progress is reachable without scrolling past individual weigh-ins

#### Scenario: Read progress with a screen reader

- **WHEN** a user navigates Progress with a screen reader
- **THEN** the latest weight, the trend's range and direction, dated values with units, and each lifting group's expanded or collapsed state are read in order

### Requirement: Workout-level lifting comparisons

Lifting results for the same exercise and setup SHALL be combined by workout session before comparison, in source note line order. A latest-change badge SHALL be absent without an earlier workout or when either compared workout has a matching line left out for review. Expanded result rows SHALL omit rep changes when either compared workout has a matching line left out for review. Set additions or removals SHALL be named.

#### Scenario: Compare a setup logged on multiple lines

- **WHEN** one workout has multiple note lines for the same setup and an earlier workout logged that setup
- **THEN** Progress combines the lines into one workout result and compares it with the earlier workout

#### Scenario: Preserve note line order

- **WHEN** annotations are stored in a different order from the note lines
- **THEN** combined sets and Today plan targets follow the note line order

#### Scenario: A set is added or dropped

- **WHEN** a workout has one more or one fewer set than the earlier comparable workout
- **THEN** the latest-change summary names the added or dropped set instead of saying "Same reps"

#### Scenario: A matching line needs review

- **WHEN** either workout being compared has a matching setup line left out because it needs review
- **THEN** Progress omits the latest-change summary rather than reporting the omitted sets as dropped or added

#### Scenario: An expanded comparison needs review

- **WHEN** either workout being compared has a matching setup line left out because it needs review
- **THEN** expanded results show the recorded sets without rep-change details

### Requirement: Non-repeating trend dates

The chart SHALL omit a middle date label when its formatted value matches either endpoint.

#### Scenario: Weigh-ins on consecutive days

- **WHEN** the midpoint date label matches either endpoint date label
- **THEN** the chart omits the midpoint label
