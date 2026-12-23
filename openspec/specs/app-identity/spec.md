# app-identity Specification

## Purpose

Defines how the Android app identifies itself to the operating system and to Firebase, so installs, permissions and backend registration all refer to the same app.

## Requirements

### Requirement: Android application ID
The Android app SHALL be built with the application ID `dev.diskard.pawisdom` for release builds and `dev.diskard.pawisdom.debug` for debug and profile builds, so a non-release build installs alongside the release app instead of replacing it.

#### Scenario: Installed package name
- **WHEN** a release build of the app is installed on an Android device
- **THEN** the device lists the installed package as `dev.diskard.pawisdom`

#### Scenario: Debug or profile package name
- **WHEN** a debug or profile build of the app is installed on an Android device
- **THEN** the device lists the installed package as `dev.diskard.pawisdom.debug`

#### Scenario: Debug build next to the release app
- **GIVEN** a device with a release build installed, holding local state and Health Connect access
- **WHEN** a debug build is installed and later uninstalled
- **THEN** the release app stays installed, and its local state and Health Connect access are unchanged

### Requirement: Firebase registration matches the application ID
The application ID of each build SHALL match an Android app registered in the Firebase project the build is configured to use. Firebase setup on the device SHALL select the client configuration for the running build's application ID.

#### Scenario: Registered Android app
- **GIVEN** the app is built with client configuration for Firebase project `pawisdom`
- **WHEN** the Android apps registered in that project are listed
- **THEN** one of them has the package name `dev.diskard.pawisdom`, and another has `dev.diskard.pawisdom.debug`

#### Scenario: Debug build connects a project
- **GIVEN** a debug build without compiled Firebase configuration
- **WHEN** the user connects a project through Google discovery or a `google-services.json` file
- **THEN** setup uses the project's Android app `dev.diskard.pawisdom.debug`, and reports that the project has no Android app for that package when it is missing

#### Scenario: Release build connects a project
- **GIVEN** a release build without compiled Firebase configuration
- **WHEN** the user connects a project through Google discovery or a `google-services.json` file
- **THEN** setup uses the project's Android app `dev.diskard.pawisdom`, ignoring any app registered as `dev.diskard.pawisdom.debug`

### Requirement: Health Connect privacy entry resolves under the application ID
The app SHALL expose its Health Connect permissions rationale under its application ID, so Health Connect can open it from the permission screens.

#### Scenario: Permissions rationale opens
- **GIVEN** the app is installed as `dev.diskard.pawisdom`
- **WHEN** the user opens the app's privacy information from Health Connect's permission screen
- **THEN** the app's health data privacy screen is shown

#### Scenario: Permissions rationale opens in a debug build
- **GIVEN** a debug build is installed as `dev.diskard.pawisdom.debug`
- **WHEN** the user opens its privacy information from Health Connect's permission screen
- **THEN** the debug build's health data privacy screen is shown

### Requirement: Launcher icon shows the Pawisdom mark
The Android app SHALL use the Pawisdom "nib drop" icon (a cream drop with a nib slit and breather hole on Pawisdom green `#285C49`) wherever Android shows the app's icon, on every supported Android version, and SHALL NOT show the Flutter default logo.

#### Scenario: Home screen and app drawer
- **WHEN** the app is installed and the user opens the launcher's home screen or app drawer
- **THEN** the app's icon shows the cream nib drop on a green background, with no Flutter logo

#### Scenario: Recent-apps screen
- **WHEN** the app is open and the user opens the recent-apps screen
- **THEN** the app's entry shows the same nib drop icon

#### Scenario: Device older than Android 8
- **GIVEN** a device that does not support adaptive icons
- **WHEN** the app is installed
- **THEN** the launcher shows a square nib drop icon at the device's density

### Requirement: Adaptive icon keeps the mark inside the safe zone
On Android 8 and later, the launcher icon SHALL be an adaptive icon with separate background and foreground layers. The whole mark SHALL sit inside the adaptive icon safe zone, so no launcher mask shape clips it.

#### Scenario: Circle, squircle and rounded-square masks
- **GIVEN** a launcher that masks icons as a circle, a squircle or a rounded square
- **WHEN** it shows the app's icon
- **THEN** the drop's tip, sides and base are fully visible and the nib slit and hole stay legible

### Requirement: Themed icon on Android 13 and later
The adaptive icon SHALL include a monochrome layer, so Android 13 and later can draw the app as a themed icon when the user turns on themed icons.

#### Scenario: Themed icons turned on
- **GIVEN** a device on Android 13 or later with themed icons turned on
- **WHEN** the user views the app's icon on the home screen
- **THEN** the icon is drawn in the system's themed colours as the drop silhouette with the nib slit and hole cut out, not as a plain square or the full-colour icon

### Requirement: Store master icon kept in the repository
The repository SHALL contain a 512 × 512 opaque PNG of the icon, suitable for the Play Store listing, along with the source artwork the Android icon resources are generated from.

#### Scenario: Store master available
- **WHEN** a maintainer prepares the Play Store listing
- **THEN** a 512 × 512 PNG of the nib drop icon with no transparent pixels is available in the repository

### Requirement: Non-release builds are labelled as debug
Debug and profile builds SHALL show the launcher label "Pawisdom Debug". Release builds SHALL show "Pawisdom". The launcher icon is the same for every build type.

#### Scenario: Both apps installed
- **GIVEN** a device with a release build and a debug build installed
- **WHEN** the user opens the app drawer
- **THEN** the release app is labelled "Pawisdom" and the debug app "Pawisdom Debug"

### Requirement: Native screens follow the journal appearance
Pawisdom's Android launch screen and Health Connect privacy screen SHALL use the journal palette in the system's light or dark appearance. The privacy screen SHALL show a heading and the full disclosure, scroll at large text sizes and open without signing in.

#### Scenario: Open the privacy explanation from Health Connect
- **WHEN** Android opens Pawisdom's privacy information in either appearance
- **THEN** the screen uses the journal palette with a heading
- **AND** the full disclosure can be read by scrolling at the largest system text size without signing in

#### Scenario: Launch in dark appearance
- **WHEN** Pawisdom launches while the system uses dark appearance
- **THEN** the launch screen uses the dark journal background and no light screen flashes before the journal appears
