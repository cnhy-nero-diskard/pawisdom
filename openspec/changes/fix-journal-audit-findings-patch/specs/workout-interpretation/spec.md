# Spec Delta

## ADDED Requirements

### Requirement: Comma lists beside other numbers

The app SHALL read a comma-separated list as reps only when the line shows which other number is the weight, whether the weight comes before or after the list. It SHALL NOT read the list as weights. When the line does not show where the reps begin, the app SHALL ask the user to review it. A rest time such as `90s` SHALL NOT be read as part of the list or as its weight.

#### Scenario: Reps for a spaced weight sequence

- **WHEN** the user enters `Row 20 x 25, 8rps` or `Row 20 x 25 x 30, 8rps` with kilograms as the default unit
- **THEN** the preview shows 8 reps at each of the listed weights

#### Scenario: Weight after the list

- **WHEN** the user enters `Row 10,10,8 40` with kilograms as the default unit
- **THEN** the preview shows sets of 10, 10 and 8 reps at 40 kg and asks the user to confirm the reps

#### Scenario: Weight before the list

- **WHEN** the user enters `Row 40kg 10,10,8`, `Row 40.5, 10, 10, 8` or `Box 10,10,8 40kg`
- **THEN** the preview shows sets of 10, 10 and 8 reps at the one weight given

#### Scenario: Unclear start of the reps

- **WHEN** the user enters `Row 40x10, 10, 8rps` or `Bench 60, 8rps, 65 x 8`
- **THEN** the app asks the user to review the line

#### Scenario: Decimal comma without a unit

- **WHEN** the user enters `Row 12,5 10rps`
- **THEN** the app does not record sets at 12 and 5, and asks the user to review the line

#### Scenario: Rest time beside the reps

- **WHEN** the user enters `Row 40kg 10, 90s rest`, `Pull-ups 10,10,8 90s rest` or `Bench 60, 8rps, 90s rest`
- **THEN** no set has a weight or rep count of 90
- **AND** the app asks the user to review the line

### Requirement: Numbers inside exercise names

The app SHALL NOT read a whole number without a unit as the weight of a comma-separated list when another word or sign follows the number, as in `45 degree`. It SHALL still read the number as the weight when only punctuation or a joining word such as `for`, `each` or `per side` stands before the list.

#### Scenario: Number inside the exercise's name

- **WHEN** the user enters `Leg press 45 degree 100, 10rps`, `Leg press 45° 100, 10rps` or `Row 2 arm 40, 10, 8rps`
- **THEN** no set has 100 or 40 reps
- **AND** the app asks the user to review the line

#### Scenario: Words between the weight and the reps

- **WHEN** the user enters `Row 40 for 10, 8rps`, `Row 40 each 10, 8rps` or `Row 40 per side, 10, 8rps` with kilograms as the default unit
- **THEN** the preview shows sets of 10 and 8 reps at 40 kg
