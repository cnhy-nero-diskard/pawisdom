# journal-navigation Specification

## Purpose

Help users move between training, past records, comparisons and settings while keeping an in-progress workout intact.

## Requirements

### Requirement: Four journal destinations
After sign-in, Pawisdom SHALL start on Today and offer labeled bottom navigation in the order Today, History, Progress, Profile, indicating the selected destination. History SHALL open the timeline and Progress SHALL open body-weight and lifting comparisons directly, including when the account has no records.

#### Scenario: Review results without passing through the timeline
- **WHEN** a user selects Progress from Today
- **THEN** Progress is the selected destination and both the weight trend and lifting progress are reachable
- **AND** the user can open the underlying dated readings and comparable workouts

#### Scenario: No results yet
- **WHEN** a new user visits History and then Progress
- **THEN** each destination explains its own empty state and offers a way back to Today

### Requirement: Workout continuity across navigation
Leaving Today for another destination SHALL keep the draft, selected routine, active exercise, plan, interpretation state and rest deadline. Returning from a record detail SHALL restore the destination and reading position it was opened from. Destination state SHALL be discarded when the account or project changes.

#### Scenario: Inspect a result during rest
- **GIVEN** a workout with a selected exercise, an unfinished note and a running rest timer
- **WHEN** the user opens a result in Progress, goes back and returns to Today
- **THEN** Progress keeps its scroll position on back
- **AND** Today shows the same note, routine and exercise, with the elapsed rest time accounted for

#### Scenario: Switch accounts
- **WHEN** the user signs out and another account signs in
- **THEN** no record, draft, timer, selection or setting from the first account appears

### Requirement: Supporting workflows in Profile
Profile SHALL group routines, gym equipment and personal shorthand under Training; connected workouts, workout-note import and weigh-in import under Data; and AI settings, app updates, and account and project actions under Settings. Applying a routine to the workout and exercise-specific actions SHALL remain in Today.

#### Scenario: Find an import
- **WHEN** a user opens Profile and selects Import workout notes or Import weigh-ins
- **THEN** the corresponding review flow opens and backing out returns to Profile

#### Scenario: Manage routines without changing the workout
- **GIVEN** Today has an active routine and an unfinished note
- **WHEN** the user opens Routines from Profile and reviews or saves a different routine
- **THEN** Today's routine, active exercise and note are unchanged

#### Scenario: Revise a saved routine's exercises
- **GIVEN** a saved routine is open in Routines from Profile
- **WHEN** the user changes its source, selects Review exercises and saves
- **THEN** the existing routine document is updated with the reviewed exercises
- **AND** no duplicate routine is created

#### Scenario: Start a separate routine while editing a saved one
- **GIVEN** a saved routine is open in Routines from Profile
- **WHEN** the user selects New routine
- **THEN** the loaded routine, name, source and items are cleared before a separate routine is composed

#### Scenario: Separate sign-out and disconnect
- **WHEN** a user of a build that connects to a user-chosen Firebase project opens Account and project
- **THEN** the connected project is identified, Sign out and Disconnect project are separate actions, and disconnecting still asks for confirmation
