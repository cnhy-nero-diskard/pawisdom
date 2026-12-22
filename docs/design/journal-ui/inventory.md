# Journal surface inventory

Paths start in lib/ unless marked Android. Android paths are relative to
android/app/src/, with Kotlin names under main/kotlin/dev/diskard/pawisdom/.
Numbers in the owner column mean journalui-N. The shell belongs to 2 and
its destinations retain their own owners. Change 6 audits every row.

References 01–04 are the concept boards in [the index](README.md).
A board number indicates direction only. A dash means no reference or no
render evidence yet. System entries identify the limit of app styling.

## Shared components

The owner approved [both light and dark component studies](components.html) on 2026-12-20.
Open the file locally with the repository fonts. Approval covers the header,
field, row, metric, source row, status notice, footer, dialog, sheet, banner
and transient feedback. Individual screen approvals remain separate.

## Journal navigation

The owner approved the [light and dark navigation studies](navigation.html)
on 2026-12-21. Based on board 03, they cover the four selected tab states, empty History
and Progress, and Profile. Today illustrates the shared transfer controls
below the header during a download. Its note is sample content for context.

## Today editor

The owner approved the [light and dark Today studies](today.html) on 2026-12-21. Each theme
shows free writing, a target proposal on exercise 3 of 12, rest with a
planned next set, and typing during rest. The keyboard illustrates the
space taken by the system.

After using the build on a phone, the owner asked for changes on 2026-12-22
that the studies don't show. Where they differ, the
[Today goldens](../../../test/goldens/journal) are current: a filled Finish
button, a fixed bar for Training context and the sync status, and
interpretations labeled with their note line.

Later that day the owner compared three layouts with that build and chose
"One focus" for guided workouts. The exercise replaces the wordmark, planned
sets appear as cells, and the rest countdown takes the cells' place. Training
context and Rest share one bar. The goldens show it with a proposal, with
planned sets and during rest.

## History, records and Progress

The [light and dark studies](records.html), based on board 03, cover the mixed
and undated timeline, the empty and failed states, a workout record, a
connected record, and Progress with many weigh-ins.

The owner approved this checkpoint in advance on 2026-12-22 so the change could
be built without a pause. They had not seen the studies at that point, so the
visual review happens on the pull request. The
[history, record and progress goldens](../../../test/goldens/journal) show the
built screens.

## Supporting screens

The owner approved the [light and dark supporting studies](supporting.html) on
2026-12-22. Based on board 04, they cover setup, sign-in, migration, recovery,
the disconnect dialog, both imports, connected workouts, AI settings, the update
and install-permission dialogs, and the Android privacy screen. Removing a Jev
key asks for confirmation, and the notes import names the number of sessions it
will save. **Enter details manually** stays out of scope.

The [setup, sign-in, migration, import, health, AI settings and update
goldens](../../../test/goldens/journal) show the built Flutter screens. The
Android privacy screen and launch have no goldens; check them on a device.

## Surfaces

| Entry path | Build mode | States | Overlays | Source file | Owning change | Reference | Evidence |
| --- | --- | --- | --- | --- | --- | --- | --- |
| App root | All | System light and dark | Shared route defaults | main.dart | 1 | 01 D | — |
| Android launcher → MainActivity | All | Launch, night, resume | System splash around app artwork | Android main/AndroidManifest.xml, main/res, MainActivity.kt | 5 | — | — |
| Launch → compiled configuration | Personal | Invalid build message | — | main.dart | 5 | — | — |
| Launch → Connecting | Emulator | Pending, failed, ready | — | main.dart | 5 | — | — |
| Launch → Startup | Personal, public | Reading, retry, project unavailable, switch project | Update menu | connection/startup.dart | 5 | [Supporting](supporting.html) | — |
| Startup → settings recovery | Public, personal | Unreadable, cleaning, cleanup failure, restart | — | connection/startup.dart | 5 | [Supporting](supporting.html) | — |
| Startup → migration | Personal, public gate | Blocked, confirm, moving, failed, retry, complete | — | connection/startup.dart | 5 | [Supporting](supporting.html) | — |
| Startup → Connect Firebase | Public | Notice, busy, cancelled, invalid file, discovery failure | System file picker and Google account consent | connection/setup.dart | 5 | [Supporting](supporting.html) | — |
| Discovery → project list | Public | Empty, choices, cancel | — | connection/setup.dart | 5 | [Supporting](supporting.html) | — |
| Discovery or file → confirmation | Public | Identifiers, cancel, connecting, error | — | connection/setup.dart | 5 | [Supporting](supporting.html) | — |
| AuthGate → account | All | Waiting, sign in, create account, validation, busy, failed | Update menu, switch project | main.dart, account.dart | 5 | [Supporting](supporting.html) | — |
| Account or journal → disconnect | Configured | Confirm, refused, disconnecting, failed | Confirmation dialog | connection/session.dart | 5 | [Supporting](supporting.html) | — |
| RestartActivity → launcher | Configured | Restart handoff | No interactive content | Android main/AndroidManifest.xml, RestartActivity.kt | 5 | — | — |
| JournalHome → tabs and actions | All | Today, History, Progress, Profile, pending writes | Dismissible JournalBanner | main.dart, journal_shell.dart | 2 | [Navigation](navigation.html) | — |
| JournalHome → History and Progress | All | Empty, return to Today | — | history.dart, history_progress.dart | 2 | [Navigation](navigation.html) | — |
| JournalHome → Profile | All | Training, Data, Settings | — | profile.dart | 2 | [Navigation](navigation.html) | — |
| Profile → Routines | All | Review and save to library | Save failure SnackBar | profile.dart, routine.dart | 2 | — | — |
| Profile → Account and project | All | Sign out, project ID and disconnect when configured | Disconnect confirmation | profile.dart | 2 | — | — |
| Today → workout note | All | Loading, failed, free, planned, typing, restoring, saving, finished | Finish SnackBar, system keyboard | live_note.dart | 3 | [Today](today.html) | — |
| Today → Choose routine | All | Paste, review, select, save, invalid | Dropdowns, save failure SnackBar | live_note.dart, routine.dart | 3 | — | — |
| Today → plan | All | Last time, proposal, repeat, active, Hard, revision, complete | Starting targets dialog, invalid input | plan_panel.dart | 3 | [Today](today.html) | — |
| Today → swap | All | Alternatives, choose, cancel | Swap dialog | swap.dart | 3 | — | — |
| Today → observation | All | Workout or exercise, category, validation | Form dialog, dropdowns | live_note.dart, training_context.dart | 3 | — | — |
| Today → rest | All | Idle, running, finished, alerts unavailable | Duration sheet, system notification permission | rest_timer.dart | 3 | [Today](today.html) | — |
| Rest → Android notification channel | Android | Enabled, blocked, rest complete, tap to reopen | System channel settings and notification layout | Android RestTimer.kt | 5 | — | — |
| Profile → personal shorthand | All | Edit, invalid, save | Rules dialog | review.dart | 3 | — | — |
| Note or record → review interpretation | All | Pending, correct, alias, invalid, confirm | Review dialog | review.dart | 3 | — | — |
| Today → Finish | All | Countdown, cancel, confirm, dismissed on route removal | Timed DialogRoute | live_note.dart, finish_confirmation.dart | 3 | 04 | — |
| Profile → gym equipment | All | Empty, stations, add, edit, invalid | Station dialog, unit menu, duplicate and save error SnackBars | profile.dart, gym.dart | 3 | — | — |
| History → timeline | All | Loading, failed, empty, dated and undated records | — | history.dart | 4 | [Records](records.html) | — |
| Progress | All | Weight chart and entries, lifting comparisons, no data | — | history_progress.dart, progress.dart | 4 | [Records](records.html) | — |
| History, Progress, Last time or linked workout → record | All | Loading, missing, original, interpretation, context, recovery, heart data | Review unavailable SnackBar | history.dart, history_progress.dart, plan_panel.dart, health.dart | 4 | [Records](records.html) | — |
| Record → activity label or remove | All | Edit, confirm, cancel, failure | Label and removal dialogs, update error SnackBar | history.dart | 4 | — | — |
| Record → recovery | All | Enter, save, cancel, failed | Recovery dialog and save error SnackBar | history.dart | 4 | — | — |
| Profile → import workout notes | All | Paste, preview, select, approve, saved, failed | System keyboard | profile.dart, import_notes.dart | 5 | [Supporting](supporting.html) | — |
| Profile → import weigh-ins | All | Input, mapping, units, dates, preview, errors, saved | Dropdowns, system file picker and keyboard | profile.dart, weights.dart | 5 | [Supporting](supporting.html) | — |
| Profile → connected workouts | Android | Unavailable, off, denied, exercise allowed, optional heart access, refreshing, result | System Health Connect permissions | profile.dart, health.dart | 5 | [Supporting](supporting.html) | — |
| Health rationale or HealthPermissionUsage alias → privacy | Android | Read disclosure | System permission host | Android main/AndroidManifest.xml, HealthPrivacyActivity.kt | 5 | [Supporting](supporting.html) | — |
| Profile → AI settings | All | Loading, absent, masked, save, replace, remove, failure | System keyboard | profile.dart, ai_settings.dart | 5 | [Supporting](supporting.html) | — |
| Pre-login → Settings or Profile → App updates | Public release | Check, busy, download, cancel, resume, deferred | Pre-login menu, journal transfer indicator | updates/settings.dart | 2 | — | — |
| Automatic or manual → update details | Public release | Current, offer, skip, later, retry, install, read-only while unsafe | Offer and deferred dialogs, result and updated SnackBars | updates/settings.dart | 5 | [Supporting](supporting.html) | — |
| Update → install | Public release | Ask, cancel, grant, return | Permission explanation dialog, system settings and package installer | updates/settings.dart, Android Updates.kt | 5 | [Supporting](supporting.html) | — |
| Any editable control | All | Focused, selection, input method visible | System keyboard and platform pickers, Flutter selection menu | EditableText via Material fields | 1 | — | — |
| Android instrumentation → BootstrapActivity, EmptyActivity, EmptyFloatingActivity | androidTest only | Test hosts outside production | AndroidX owns layout | Android androidTest/AndroidManifest.xml | 6 | — | — |

## Feedback states

Each row lists what a surface says in each state. A failure names the action and
what to do next, and never shows the error's own text
([failure.dart](../../../lib/failure.dart)). A failed save stays until it is
closed. In the evidence, `name-*` is a pair of light and dark
[goldens](../../../test/goldens/journal), and `file: name` is a test under test/.
[inventory_test.dart](../../../test/inventory_test.dart) checks that each exists.

| Surface | States | Evidence |
| --- | --- | --- |
| Any failure | Offline, permission denied, quota reached, disconnecting, anything else | `feedback_test: failures name the action and what to do next` |
| Startup | Loading, could not connect, unreadable settings, cleanup failed | `updates/access_test: updates stay reachable during a stalled Firebase connection` `connection/startup_test: a connection failure offers retry with the same record` `connection/startup_test: an unreadable record opens no project` `connection/startup_test: a failed cleanup opens nothing and offers a restart` |
| Migration | Confirm, moving, failed, complete, blocked | `migration-*-confirm` `migration-*-failed` `migration-*-blocked` `connection/startup_test: retries a failed migration step` |
| Connect Firebase | Finding projects, Google access denied, no matching app, unreadable file, not saved | `setup-*-refused` `connection/setup_test: denial explains itself and offers retry and file import` `connection/setup_test: no key or token appears in any feedback` `connection/startup_test: a failed save connects nothing` |
| Sign-in | Signing in, wrong email or password, offline | `sign-in-*` `account_test: a failure shows beside what it concerns` |
| Sign-out and disconnect | Checking changes, offline and kept, restarting | `connection/session_test: pending offline writes keep the connection under a new generation` `account_test: a refused project switch explains itself on sign-in` |
| Today note | Opening, could not load | `feedback_test: Today tells opening from a failed read` |
| Today sync | Saved on this device and waiting to sync, synced | `today_editor_test: sync status waits out ordinary saves and then holds` |
| Today → Finish | Finished, saved here and waiting to sync, refused | `feedback_test: online only confirms it` `feedback_test: offline says it is saved here and waits to sync` `feedback_test: says so later when the connection just dropped` `feedback_test: a refusal reads differently and returns the note` |
| Today → rest | Alerts denied, timer unavailable | `feedback_test: the rest timer says when it fails or cannot alert` |
| Today → plan | History unavailable | `today_editor_test: unavailable history retries, then defer, repeat or accept` |
| Today → swap | No stations, finding, no match, unavailable | `feedback_test: a swap without stations says where to add them` `swap_test: busy station, failed suggestion, retry and no suitable substitute` |
| Today → observation | Nothing entered | `feedback_test: training context asks for something to add` |
| Routines | Loading, empty, could not load, nothing pasted, not saved | `feedback_test: a routine that fails to save says so after closing` `feedback_test: $name: loading, empty and failed` |
| Gym equipment | Loading, empty, could not load, invalid, not saved | `feedback_test: $name: loading, empty and failed` `feedback_test: a failed save stays until it is closed` `routine_forms_test: duplicate station and invalid step keep entries for correction` |
| History | Loading, empty, could not load, waiting to sync | `history-*-loading` `history-*-empty` `history-*-failed` `history-*-mixed` |
| Progress | Loading, empty, could not load | `history_test: a failed read reaches Progress too` `journal_shell_test: labeled tabs, draft focus and empty returns at 320 dp in $mode` |
| Record | Missing, could not load, label or recovery not saved | `history_test: a missing record says so` `feedback_test: a record that fails to load or save says what to do` |
| Import workout notes | Nothing pasted, invalid date, saving, saved, interrupted | `import-notes-*-review` `import-notes-*-saved` `feedback_test: interrupted imports keep their details private` `import_test: an interrupted save resumes the same sessions` |
| Import weigh-ins | Valid, duplicate and invalid readings, number to save, saved, interrupted | `import-weights-*-review` `import-weights-*-problem` `weights_test: names why each CSV row is or is not saved` `weights_test: an interrupted save keeps the readings to retry` |
| Connected workouts | Not installed, access denied, refreshing, nothing yet, offline, could not read, refreshed | `health-*` `health_test: a device without Health Connect keeps manual entry` `health_test: denied access imports nothing and says how to go on` `health_test: tells empty, offline and failed reads apart` |
| AI settings | Loading, could not read, checking, saved, rejected, not saved | `ai_settings_test: does not claim there is no key before it has read one` `ai_settings_test: a rejected key is marked at its field and not saved` `ai_settings_test: a failed write says the key was not updated` |
| App updates | Checking, downloading, waiting for a workout, install permission denied, failed | `updates/settings_test: manual check in Profile and one cancellable transfer across tabs` `updates/settings_test: a declined install says so and can be retried` |

## TalkBack walkthrough

Walked on 2026-12-22 with TalkBack 17 on an API 37 emulator, using a debug build
and a demo account on local Firebase emulators. Every step used touch: explore,
swipe to the next item and double-tap.

| Step | What TalkBack says | Found and fixed |
| --- | --- | --- |
| Sign in with an empty form, then with an account | Each field by name, the error beside its field, "Signing in", "Opening your workout" | Empty fields got a vague account error. Each now names what to enter. `account_test: a failure shows beside what it concerns` |
| Choose a routine and accept its target | Fields, headings and each routine with its exercises, then "Set 1 of 3, planned 12.5 kg × 13, current" | The exercise options were ivory on ivory, because the sheet took the colors of the header. `exercise-options-*-320-at-200` `surface_layout_test: $name fits 320 dp at 200% text in ${mode.name}` |
| Rest | Silent while it counts. On touch, "Rest, 38 seconds left, Planned, set 3 of 3, 10 kg × 12". At the end, the phone alert once. | The Rest duration button had no name. The end was spoken twice: by the alert and by the header, where the focus landed. `rest_timer_test: leaves the announcement to an alert that speaks` |
| Finish the workout | "Finish this workout?", "Continuing workout in 27 seconds", both actions, "Workout finished" | The dialog closed about four seconds after TalkBack had read its title. A screen reader user now has 30 seconds. `feedback_test: leaves a screen reader time to hear the question` |
| History and a record's detail | Days as headings, each record with its source, then each section with its position in the list | A missing weight, shown as "? ?", was skipped. It now says "unknown weight". `journal_components_test: a screen reader hears that a value is missing` |
| Profile and Import weigh-ins with new, repeated and invalid readings | Each row with its status, "Save 1 valid reading", "Saved 3 new weigh-ins" | A weight was read before its date, as an item of its own. Each row is now one item. `weights_test: names why each CSV row is or is not saved` |
| Progress | "Body weight trend. Latest 72.4 kg. Range 72.4 kg to 73.1 kg. Down 0.7 kg since Dec 1, 2026", and each lift with its latest change | Nothing to fix |

## Coverage check

Repeat from the repository root when routes change. The initial scan found
no modal bottom sheet. Inline views and dropdowns are listed with their hosts.

```sh
rg 'Route|Navigator|showDialog|showModalBottomSheet|SnackBar|MaterialBanner|PopupMenuButton|NotificationChannel|<activity|DropdownButton|extends .*Widget' lib android
```
