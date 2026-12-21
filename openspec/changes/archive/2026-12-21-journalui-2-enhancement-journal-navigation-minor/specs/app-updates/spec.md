# Spec Delta

## MODIFIED Requirements

### Requirement: User control
Pawisdom SHALL show version, notes and actions to download, defer or skip. It SHALL require explicit download consent and defer prompts and installation during active workouts.

#### Scenario: Later or skip
- **WHEN** the user selects Later or Skip this version
- **THEN** no APK downloads and automatic prompts wait until the next eligible check for Later or a newer version for Skip
- **AND** manual checks can still offer a skipped version

#### Scenario: Workout starts during download
- **WHEN** a download completes during a workout
- **THEN** installation waits until the workout ends and the user resumes the update

#### Scenario: Offer found while on another destination
- **WHEN** an automatic check finds an eligible release while no workout is active and the user is on History, Progress or Profile
- **THEN** one update prompt appears on that destination without the user opening Profile

### Requirement: Verified Android handoff
Pawisdom SHALL show download progress and cancellation, verify SHA-256 against the corresponding asset, package identity, higher version code and matching installed signer, and require Android installation confirmation.

#### Scenario: Invalid or incomplete download
- **WHEN** cancellation, interruption or any verification failure occurs
- **THEN** the unusable file is discarded and the installer stays closed

#### Scenario: Installation declined
- **WHEN** permission is denied or Android confirmation is cancelled
- **THEN** the current app remains usable without repeated prompts and the user can retry

#### Scenario: Accepted upgrade
- **WHEN** the user approves the verified update through Android
- **THEN** the newer version opens with local settings and the Firebase connection preserved

#### Scenario: Download continues across destinations
- **WHEN** a download is in progress and the user moves between Today, History, Progress and Profile
- **THEN** download progress and a cancel action are reachable on each destination
- **AND** the transfer continues until it completes or the user cancels it
