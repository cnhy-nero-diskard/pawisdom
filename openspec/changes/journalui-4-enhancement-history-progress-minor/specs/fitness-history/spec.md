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
