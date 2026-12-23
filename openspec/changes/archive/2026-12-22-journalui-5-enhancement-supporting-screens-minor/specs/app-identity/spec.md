# Spec Delta

## ADDED Requirements

### Requirement: Native screens follow the journal appearance
Pawisdom's Android launch screen and Health Connect privacy screen SHALL use the journal palette in the system's light or dark appearance. The privacy screen SHALL show a heading and the full disclosure, scroll at large text sizes and open without signing in.

#### Scenario: Open the privacy explanation from Health Connect
- **WHEN** Android opens Pawisdom's privacy information in either appearance
- **THEN** the screen uses the journal palette with a heading
- **AND** the full disclosure can be read by scrolling at the largest system text size without signing in

#### Scenario: Launch in dark appearance
- **WHEN** Pawisdom launches while the system uses dark appearance
- **THEN** the launch screen uses the dark journal background and no light screen flashes before the journal appears
