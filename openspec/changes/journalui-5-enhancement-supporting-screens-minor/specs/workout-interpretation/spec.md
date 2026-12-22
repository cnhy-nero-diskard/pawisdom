# Spec Delta

## MODIFIED Requirements

### Requirement: Reviewed historical note import

The app SHALL accept pasted historical notes and present proposed sessions and interpreted rows alongside the source. The user SHALL be able to correct boundaries, dates, and fields, and explicitly approve what enters history. Date-validation feedback SHALL match the selected sessions and their current boundaries. A focused date field SHALL remain visible while the keyboard is open, and approval SHALL remain reachable by scrolling. Import retries SHALL preserve one result per approved session in the same batch.

#### Scenario: Review mixed sessions before approval

- **WHEN** the user pastes multiple workout blocks with mixed units and one missing date
- **THEN** the preview shows the proposed boundaries, original text, and interpreted data, with the missing date open for review
- **AND** the user can correct the preview or approve an undated session before it enters history

#### Scenario: Exclude or merge a session with an invalid date

- **WHEN** approval marks an invalid date and the user excludes that session or merges it into a session with a valid date
- **THEN** date-validation feedback is recalculated against the sessions still selected for approval
- **AND** a failed save is reported as a save error rather than as a date error

#### Scenario: Start another import after saving

- **WHEN** the user starts another import after a successful save
- **THEN** the previous date-validation feedback is cleared
- **AND** a new valid preview does not show a date error

#### Scenario: Edit a date with the keyboard open

- **WHEN** the user focuses a date field while the keyboard is open on a short or landscape screen
- **THEN** the focused field remains visible and tappable
- **AND** the approval action remains reachable by scrolling

#### Scenario: Retry an interrupted import

- **WHEN** saving an approved batch is interrupted and the user retries it
- **THEN** every approved session is available once and retains its source and reviewed interpretation
