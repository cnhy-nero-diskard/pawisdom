# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

### Requirement: Non-release builds are labelled as debug
Debug and profile builds SHALL show the launcher label "Pawisdom Debug". Release builds SHALL show "Pawisdom". The launcher icon is the same for every build type.

#### Scenario: Both apps installed
- **GIVEN** a device with a release build and a debug build installed
- **WHEN** the user opens the app drawer
- **THEN** the release app is labelled "Pawisdom" and the debug app "Pawisdom Debug"
