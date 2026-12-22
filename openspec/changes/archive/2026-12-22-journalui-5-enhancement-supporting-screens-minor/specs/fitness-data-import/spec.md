# Spec Delta

## MODIFIED Requirements

### Requirement: Reviewed Arboleaf export import

The app SHALL accept an Arboleaf measurement export, either the XLSX workbook the app produces or a CSV, and preview the parsed date or time, body weight, and unit. The user SHALL be able to review duplicate, incomplete, or invalid rows and confirm the valid measurements to save.

#### Scenario: Review a partly valid export

- **WHEN** an export has two valid weigh-ins, a row with a missing unit, and a row with an invalid measurement
- **THEN** the preview shows the valid readings and indicates which rows need a correction
- **AND** confirming the valid readings makes those readings available in body-weight history

#### Scenario: Select an overlapping export again

- **WHEN** a later export includes an earlier imported reading and a new reading
- **THEN** the preview identifies the earlier reading and the new one
- **AND** saving the import adds one copy of the new reading

#### Scenario: Preview an export containing only duplicates

- **WHEN** every reading in an export was already imported
- **THEN** the preview identifies every reading as already included
- **AND** the user is told that all readings are already included and is offered another export instead of mapping advice

#### Scenario: Keep mapping guidance for unreadable rows

- **WHEN** an export contains unreadable rows and no reading can be saved
- **THEN** the preview keeps the guidance to check the column mapping or choose another export
- **AND** it does not report that all readings are already included

### Requirement: Enable Health Connect activity import

The app SHALL let the user enable importing completed exercise sessions from Health Connect to their fitness history. It SHALL request permission to read exercises and allow separate permission for optional heart-rate details. The app SHALL report unavailable or revoked access with the next permitted action and keep manual activity entry available.

#### Scenario: Import from the Huawei Health route

- **GIVEN** Health Sync has written a completed Huawei Health workout to Health Connect and the user allows exercise reads
- **WHEN** the app refreshes connected workouts
- **THEN** the workout is available in the fitness timeline with its recorded time, duration, type or title, and source

#### Scenario: Continue with exercise permission only

- **WHEN** the user grants exercise permission and declines heart-rate permission
- **THEN** completed workouts remain available to import
- **AND** their heart-rate fields are empty

#### Scenario: Keep using the journal without a connection

- **WHEN** the user declines exercise access or Health Connect is unavailable
- **THEN** the app shows the connection state and the user can still log cardio and sport manually

#### Scenario: Refresh after exercise access is revoked

- **GIVEN** workout import is enabled and a previous refresh reported a result
- **WHEN** exercise access has been revoked and the user refreshes workouts
- **THEN** the previous result is cleared when refresh starts
- **AND** the refresh reports that exercise access is not allowed and explains how to go on
