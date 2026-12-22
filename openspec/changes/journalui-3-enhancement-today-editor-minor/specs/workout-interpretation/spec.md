# Spec Delta

## MODIFIED Requirements

### Requirement: Per-set shorthand

The app SHALL interpret an `x`-separated weight or rep sequence as values for successive sets and apply a single value across the applicable sets. The app SHALL use an explicit set count or an unambiguous sequence length before applying the user's three-set default. Commas SHALL separate whole-number reps in the same way when the line gives a weight separately, and SHALL NOT join weights. Weight units and `rps` SHALL be recognized in either order.

#### Scenario: Expand matching weight and rep sequences

- **WHEN** the user enters `Plated seated row 26.3x28.8x31.3kg 12x12x10rps`
- **THEN** the app shows 12 reps at 26.3 kg, 12 at 28.8 kg, and 10 at 31.3 kg

#### Scenario: Repeat a single value across two sets

- **WHEN** the user enters `12.5kg 12x10rps` or `57.9kgx57.9kg 12rps`
- **THEN** the first entry shows two sets with 12 and 10 reps at 12.5 kg
- **AND** the second shows two sets of 12 reps at 57.9 kg

#### Scenario: Apply the three-set default

- **WHEN** the user enters `12rps 10kg` with the three-set default and gives no set count elsewhere in the line
- **THEN** the preview shows three sets of 12 reps at 10 kg and identifies the set count as a default

#### Scenario: Interpret an unlabelled rep sequence

- **WHEN** the user enters `Leg press plated 20x15x15 95x115x115lbs`
- **THEN** the preview shows a plated leg press with 20 reps at 95 lb and two sets of 15 reps at 115 lb
- **AND** the source and inferred meaning of `20x15x15` are available for review

#### Scenario: Interpret a comma-separated rep list

- **WHEN** the user enters `Row 40kg 10,10,8`, `Row 40kg 10, 10, 8` or `Row 40kg,10,10,8`
- **THEN** the preview shows sets of 10, 10 and 8 reps at 40 kg

#### Scenario: Keep an ambiguous comma for review

- **WHEN** the user enters `Row 12,5kg 10rps`
- **THEN** the app does not record sets at 12 kg and 5 kg, and asks the user to review the line
