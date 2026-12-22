# Spec Delta

## ADDED Requirements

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
Lifting results for the same exercise and setup SHALL be combined by workout session before comparison. A latest-change badge SHALL be absent without an earlier workout, and set additions or removals SHALL be named.

#### Scenario: Compare a setup logged on multiple lines
- **WHEN** one workout has multiple note lines for the same setup and an earlier workout logged that setup
- **THEN** Progress combines the lines into one workout result and compares it with the earlier workout

#### Scenario: A set is added or dropped
- **WHEN** a workout has one more or one fewer set than the earlier comparable workout
- **THEN** the latest-change summary names the added or dropped set instead of saying "Same reps"

### Requirement: Non-repeating trend dates
The chart SHALL omit a middle date label when its formatted value matches either endpoint.

#### Scenario: Weigh-ins on consecutive days
- **WHEN** the midpoint date label matches either endpoint date label
- **THEN** the chart omits the midpoint label
