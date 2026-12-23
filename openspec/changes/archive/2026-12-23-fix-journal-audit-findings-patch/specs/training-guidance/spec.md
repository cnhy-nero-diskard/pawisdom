# Spec Delta

## ADDED Requirements

### Requirement: Routine exercises follow their text

A saved routine's exercises SHALL match the lines of its saved text, in the same order, whether or not the user reviewed them before saving. When the text changes, the app SHALL keep the name, station, attachment and movement of each exercise whose line is unchanged, and SHALL read new and changed lines from the text.

#### Scenario: Save without reviewing

- **GIVEN** a saved routine with the line `Cable row` is open for editing
- **WHEN** the user adds the line `Leg press` and saves without selecting Review exercises
- **THEN** the saved routine lists Cable row and Leg press

#### Scenario: Add a line to a routine set up by hand

- **GIVEN** a saved routine with the lines `Cable raise` and `Pushdown`, where the user renamed the first exercise to Single-arm cable raise and chose a station and attachment for both
- **WHEN** the user adds the line `Face pull`, reviews and saves
- **THEN** the first two exercises keep their names, stations, attachments and movements
- **AND** Face pull is added as the third exercise

#### Scenario: Remove one of two equal lines

- **GIVEN** a routine lists `Curl` on Tower A, then `Row`, then `Curl` on Tower B, with both stations chosen by hand
- **WHEN** the user deletes the first `Curl` line and saves
- **THEN** the routine lists Row, then Curl on Tower B

#### Scenario: Move or renumber lines

- **WHEN** the user reorders the lines of a routine or changes only their bullets or numbers
- **THEN** each exercise keeps its setup and follows its line to the new position

#### Scenario: Remove all the text

- **WHEN** the user clears the text of a routine and selects Save
- **THEN** the app asks for at least one exercise and the saved routine is unchanged

#### Scenario: Open a routine that disagrees with its text

- **GIVEN** a routine was saved earlier with the text `Cable row` and `Leg press` but only the exercise Cable row
- **WHEN** the user opens it for editing
- **THEN** the editor shows both exercises, and Cable row keeps its setup

#### Scenario: Open a routine without text

- **GIVEN** a routine was saved with exercises and no text
- **WHEN** the user opens it for editing
- **THEN** the editor shows a line for each exercise, and each exercise keeps its setup
