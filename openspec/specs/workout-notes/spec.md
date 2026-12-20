# workout-notes Specification

## Purpose

Let the user train from a freeform note and record what they did and how they felt with minimal interaction between sets.

## Requirements

### Requirement: Freeform workout session

The app SHALL let the user start or resume a workout note and finish it from the same editor. The user SHALL be able to log an exercise and its completed sets in one line, with or without a routine attached.

#### Scenario: Log an exercise after all sets

- **WHEN** the user finishes a plated seated row and writes its name, weights, and reps in a blank workout note
- **THEN** the line is retained in the note as the record of the exercise
- **AND** the user can continue typing or finish the session from the editor

### Requirement: Draft and session persistence

The app SHALL save draft and finished notes to the user's account and retain edits made offline on the device for synchronization when connectivity returns. Annotation status SHALL be independent of saving a note.

#### Scenario: Finish a workout with poor connectivity

- **WHEN** a signed-in user loses connectivity after opening a workout and finishes it while interpretation is pending
- **THEN** the note remains available after reopening the app
- **AND** the saved note syncs after connectivity returns
- **AND** the pending interpretation is visible and can complete independently

### Requirement: Configurable rest timer

The app SHALL provide a rest timer in the workout note with a user-configurable duration. A rest action SHALL start the countdown on the device and surface the next set target when one exists. The timer SHALL resume its displayed state from its deadline after the app is backgrounded.

#### Scenario: Rest between sets

- **WHEN** the user taps Rest after a set
- **THEN** the countdown starts immediately and the next planned target is visible when available
- **AND** the completed weight and reps remain open until the user records them in the note

#### Scenario: Return after the timer expires

- **WHEN** the phone is locked during rest and the deadline passes
- **THEN** the app restores the completed timer state on return
- **AND** the user receives the local completion alert when the device allows it

### Requirement: Training and recovery context

The app SHALL accept optional effort, before- and after-exercise heart rate as a zone label or BPM, and free-text notes before or after a workout. The user SHALL be able to attach a later soreness or recovery note to the original session.

#### Scenario: Record a quick exercise observation

- **WHEN** the user enters an effort label and the before and after heart-rate readings for an exercise
- **THEN** the app shows the effort and preserves the reported readings with their timing and representation

#### Scenario: Record next-day soreness

- **WHEN** the user attaches a soreness note to yesterday's workout
- **THEN** the app displays it with its own date and the linked workout

### Requirement: Manual cardio and sport activity

The app SHALL accept manually logged cardio and sport activity in a freeform note, including activities in a lifting session and standalone activities.

#### Scenario: Log a warm-up and a sport session

- **WHEN** the user logs a `20 min elliptical warm-up` in a workout and `pickleball 75 min` on another day
- **THEN** the app retains the elliptical entry with the workout and shows pickleball as a standalone activity
- **AND** both entries display their reported duration

### Requirement: Confirmed workout finish

Finish SHALL finish a workout only after the user explicitly confirms within a visible countdown, 5 seconds by default. Continue workout SHALL be the default action. Any outcome other than explicit confirmation SHALL keep the workout, with its note, routine, rest timer and pending interpretations, unchanged.

#### Scenario: Confirm within the countdown

- **WHEN** the user taps Finish and then taps Finish workout before the countdown ends
- **THEN** the workout is saved as a finished session once
- **AND** the editor starts a new, empty workout

#### Scenario: Countdown expires

- **WHEN** the user taps Finish and does nothing until the countdown ends
- **THEN** the confirmation closes
- **AND** the workout is not finished
- **AND** the note text, routine, active exercise and rest timer are unchanged

#### Scenario: Continue workout

- **WHEN** the user taps Finish and then taps Continue workout
- **THEN** the confirmation closes and the workout is not finished

#### Scenario: Dismiss or go back

- **WHEN** the user taps outside the confirmation or presses Back while it is open
- **THEN** the confirmation closes and the workout is not finished

#### Scenario: Leave the app

- **WHEN** the app is sent to the background while the confirmation is open
- **THEN** the confirmation is cancelled
- **AND** after returning to the app the workout is not finished and its state is unchanged

#### Scenario: Rapid repeated taps

- **WHEN** the user taps Finish several times in quick succession, or taps Finish workout more than once
- **THEN** at most one confirmation is shown
- **AND** at most one finished session is saved

#### Scenario: Manual activity

- **WHEN** the note holds only a standalone activity such as `pickleball 75 min` and the user taps Finish
- **THEN** the same confirmation is required before the activity is saved
