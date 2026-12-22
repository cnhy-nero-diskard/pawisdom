@Tags(['golden'])
library;

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/account.dart';
import 'package:pawisdom/ai_settings.dart';
import 'package:pawisdom/connection/discovery.dart';
import 'package:pawisdom/connection/record.dart';
import 'package:pawisdom/connection/session.dart';
import 'package:pawisdom/connection/setup.dart';
import 'package:pawisdom/health.dart';
import 'package:pawisdom/import_notes.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/weights.dart';

import 'account_test.dart' show FakeAuth;
import 'connection/discovery_fakes.dart';
import 'connection/fixtures.dart';
import 'connection/startup_harness.dart';
import 'journal_harness.dart';
import 'records_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadJournalFonts);
  Future<void> capture(String name) => expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/journal/$name.png'),
  );
  Future<void> tap(WidgetTester t, String label) async {
    await t.ensureVisible(find.text(label));
    await t.tap(find.text(label));
    await t.pumpAndSettle();
  }

  for (final mode in Brightness.values) {
    ConnectionSession session({bool legacy = false}) {
      final record = legacy
          ? ConnectionRecord.migrate(null, fixtureConfig).completeMigration()
          : ConnectionRecord.connect(null, fixtureConfig);
      final session = ConnectionSession(
        record: record.markJournalOpened(),
        save: (_) async {},
        waitForPendingWrites: () => Completer<void>().future,
        restart: () async {},
      );
      addTearDown(session.dispose);
      return session;
    }

    testWidgets('setup ${mode.name}', (t) async {
      final google = FakeAuthorizer(deny: true);
      final api = FakeApi()..standard();
      await showScreen(
        t,
        Setup(
          onConfirmed: (_) async => throw StateError('full'),
          pickFile: () async => null,
          startDiscovery: () =>
              DiscoverySession.start(google, fetch: api.fetch),
        ),
        brightness: mode,
      );
      await capture('setup-${mode.name}-start');
      await tap(t, 'Find my projects with Google');
      await capture('setup-${mode.name}-refused');
      google.deny = false;
      await tap(t, 'Try Google again');
      await capture('setup-${mode.name}-projects');
      await tap(t, 'My journal');
      await tap(t, 'Connect');
      await capture('setup-${mode.name}-confirm');
    });

    testWidgets('sign-in ${mode.name}', (t) async {
      final auth = FakeAuth()
        ..failure = FirebaseAuthException(
          code: 'wrong-password',
          message: 'The password is not correct.',
        );
      await showScreen(
        t,
        ConnectionScope(
          session: session(),
          child: SignIn(auth: auth),
        ),
        brightness: mode,
      );
      await t.enterText(find.byType(TextField).first, 'paw@example.com');
      await t.enterText(find.byType(TextField).last, 'password');
      FocusManager.instance.primaryFocus?.unfocus();
      await tap(t, 'Sign in');
      await capture('sign-in-${mode.name}');
    });

    testWidgets('import start ${mode.name}', (t) async {
      await showScreen(
        t,
        HistoricalImport(store: MemoryStore()),
        brightness: mode,
      );
      await capture('import-notes-${mode.name}-paste');
      await showScreen(t, WeightImport(store: MemoryStore()), brightness: mode);
      await t.enterText(find.byType(TextField), 'Date,"70');
      FocusManager.instance.primaryFocus?.unfocus();
      await tap(t, 'Preview CSV');
      await capture('import-weights-${mode.name}-problem');
    });

    testWidgets('update offer ${mode.name}', (t) async {
      await showScreen(
        t,
        Builder(
          builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('App updates')),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                JournalEntry(
                  'Check for updates',
                  onPressed: () => showJournalChoice<String>(
                    context,
                    title: 'Pawisdom 1.2.3 (+9)',
                    message:
                        'Imports, connected workouts and settings now match the '
                        'rest of the journal.',
                    choices: const [
                      ('Skip this version', 'skip'),
                      ('Later', null),
                      ('Download', 'download'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        brightness: mode,
      );
      await tap(t, 'Check for updates');
      await capture('update-offer-${mode.name}');
    });

    for (final narrow in [false, true]) {
      final variant = '${mode.name}${narrow ? '-320-at-200' : ''}';
      final height = narrow ? 1900.0 : 880.0;

      testWidgets('migration $variant', (t) async {
        final launch = Harness()..compiled = fixtureConfig;
        await showScreen(
          t,
          launch.startup,
          brightness: mode,
          narrow: narrow,
          height: height,
        );
        await capture('migration-$variant-confirm');
        launch.migrateError = StateError('offline');
        await tap(t, 'Start the move');
        await capture('migration-$variant-failed');
      });

      testWidgets('blocked migration $variant', (t) async {
        await showScreen(
          t,
          (Harness()..legacy = true).startup,
          brightness: mode,
          narrow: narrow,
          height: height,
        );
        await capture('migration-$variant-blocked');
      });

      testWidgets('disconnect $variant', (t) async {
        await showScreen(
          t,
          ConnectionScope(
            session: session(legacy: true),
            child: SignIn(auth: FakeAuth()),
          ),
          brightness: mode,
          narrow: narrow,
          height: height,
        );
        await tap(t, 'Use a different project');
        await capture('disconnect-$variant');
      });

      final tall = narrow ? 3200.0 : 1100.0;

      testWidgets('note import $variant', (t) async {
        await showScreen(
          t,
          HistoricalImport(store: MemoryStore()),
          brightness: mode,
          narrow: narrow,
          height: tall,
        );
        await t.enterText(
          find.byType(TextField),
          '2026-12-20\nBench press 60kg 8,8,7\nSeated row 30kg 12,12\n\n'
          'Squats 80kg 5,5,5',
        );
        await tap(t, 'Preview sessions');
        await t.enterText(find.byType(TextFormField).last, '20 Dec');
        FocusManager.instance.primaryFocus?.unfocus();
        await tap(t, 'Approve 2 sessions');
        await capture('import-notes-$variant-review');
        await t.enterText(find.byType(TextFormField).last, '');
        FocusManager.instance.primaryFocus?.unfocus();
        await tap(t, 'Approve 2 sessions');
        await capture('import-notes-$variant-saved');
      });

      testWidgets('weigh-in import $variant', (t) async {
        await showScreen(
          t,
          WeightImport(store: MemoryStore()),
          brightness: mode,
          narrow: narrow,
          height: tall,
        );
        await t.enterText(
          find.byType(TextField),
          'Date,Weight,Unit\n2026-12-20 07:10,72.4,kg\n'
          '2026-12-20 07:10,72.4,kg\n2026-12-18 07:05,72.6,\n'
          '2026-12-16 07:00,no reading,kg',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tap(t, 'Preview CSV');
        await capture('import-weights-$variant-review');
      });

      testWidgets('connected workouts $variant', (t) async {
        final connection = ConnectedWorkouts(MemoryStore())
          ..available = true
          ..enabled = true
          ..exercise = true
          ..outcome = JournalStatus.success
          ..message = 'Refreshed 3 connected workouts.';
        addTearDown(connection.dispose);
        await showScreen(
          t,
          HealthSettings(connection: connection),
          brightness: mode,
          narrow: narrow,
          height: narrow ? 1900 : 880,
        );
        await capture('health-$variant');
      });

      testWidgets('AI settings $variant', (t) async {
        final store = MemoryStore()
          ..docs['settings/ai'] = {jevKeyField: 'dummy-key-abcd'};
        await showScreen(
          t,
          AiSettings(store: store),
          brightness: mode,
          narrow: narrow,
          height: narrow ? 1900 : 880,
        );
        await capture('ai-settings-$variant');
      });
    }
  }
}
