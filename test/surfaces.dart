import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/account.dart';
import 'package:pawisdom/ai_settings.dart';
import 'package:pawisdom/connection/config.dart';
import 'package:pawisdom/connection/discovery.dart';
import 'package:pawisdom/connection/record.dart';
import 'package:pawisdom/connection/session.dart';
import 'package:pawisdom/connection/setup.dart';
import 'package:pawisdom/connection/startup.dart';
import 'package:pawisdom/decisions.dart';
import 'package:pawisdom/gym.dart';
import 'package:pawisdom/health.dart';
import 'package:pawisdom/history.dart';
import 'package:pawisdom/import_notes.dart';
import 'package:pawisdom/interpretation.dart';
import 'package:pawisdom/jev.dart' show KeyCheck;
import 'package:pawisdom/journal_components.dart' show JournalStatus;
import 'package:pawisdom/journal_shell.dart';
import 'package:pawisdom/main.dart';
import 'package:pawisdom/model.dart';
import 'package:pawisdom/plan_panel.dart';
import 'package:pawisdom/profile.dart';
import 'package:pawisdom/rest_timer.dart';
import 'package:pawisdom/routine.dart';
import 'package:pawisdom/today_editor.dart';
import 'package:pawisdom/updates/checks.dart';
import 'package:pawisdom/updates/download.dart';
import 'package:pawisdom/updates/release.dart';
import 'package:pawisdom/updates/settings.dart';
import 'package:pawisdom/weights.dart';

import 'account_test.dart' show FakeAuth;
import 'connection/discovery_fakes.dart';
import 'connection/fixtures.dart';
import 'connection/startup_harness.dart';
import 'journal_harness.dart';
import 'records_harness.dart';

/// Opens screens as the reader with the least room sees them: a phone 320 dp
/// wide, with text at 200%.
class Stage {
  Stage(this.t, this.mode);
  final WidgetTester t;
  final Brightness mode;

  /// A short phone, for dialogs and anything that has to stay in reach.
  static const phone = 640.0;

  /// Shows [screen]. A page that scrolls takes a [height] that fits it all.
  Future<void> show(
    Widget screen, {
    double height = phone,
    bool settle = true,
  }) async {
    await showScreen(
      t,
      KeyedSubtree(key: UniqueKey(), child: screen),
      brightness: mode,
      narrow: true,
      height: height,
      settle: false,
    );
    settle ? await settled() : await wait();
  }

  /// The whole journal, on [tab].
  Future<void> journal(
    MemoryStore store, {
    String tab = 'Today',
    double height = phone,
    bool settle = true,
  }) async {
    mockRest(t);
    await openJournal(
      t,
      store,
      brightness: mode,
      narrow: true,
      height: height,
      settle: false,
    );
    settle ? await settled() : await wait();
    if (tab != 'Today') await t.tap(find.byKey(ValueKey(tab)));
    settle ? await settled() : await wait();
  }

  Future<void> record(String id, {double height = phone}) async {
    final store = MemoryStore([fullWorkout, soreness, pickleball]);
    await openRecord(t, store, id, brightness: mode, narrow: true);
    t.view.physicalSize = Size(320, height);
    await settled();
  }

  /// Fails within seconds when something never stops moving.
  Future<void> settled() => t.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 20),
  );

  /// Lets a page with an endless progress bar reach a fixed frame.
  Future<void> wait() => t.pump(const Duration(milliseconds: 500));

  Future<void> tap(String label, {bool settle = true}) =>
      press(find.text(label), settle: settle);

  Future<void> press(Finder target, {bool settle = true}) async {
    if (target.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        target,
        120,
        scrollable: find.byType(Scrollable).first,
      );
    }
    // The last match, so a dialog wins over the page behind it.
    await t.ensureVisible(target.last);
    await t.pump();
    await t.tap(target.last);
    settle ? await settled() : await wait();
  }

  Future<void> type(Finder field, String text) async {
    await t.enterText(field, text);
    await settled();
  }

  void unfocus() => FocusManager.instance.primaryFocus?.unfocus();

  /// Opens the keyboard on [field], which has to stay in sight above it.
  Future<void> keyboard(Finder field) async {
    await t.showKeyboard(field);
    t.view.viewInsets = const FakeViewPadding(bottom: keyboardHeight);
    await settled();
  }

  static const keyboardHeight = 270.0;

  /// Closes the surface and runs out the timers it leaves behind.
  Future<void> close() async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 1));
  }
}

Finder _fields([Type type = TextFormField]) => find.byType(type);

const _longStation = 'Adjustable dual cable crossover with lat bar, tower B';

final _stations = <Json>[
  {
    'id': 'b',
    'name': 'Tower B',
    'aliases': ['TB', 'east tower'],
    'attachments': ['Wrist handles', 'Rope'],
    'increment': 2.5,
    'unit': 'kg',
    'moves': [
      {'exercise': 'Cable raise', 'movement': 'shoulders'},
    ],
  },
  {
    'id': 'long',
    'name': _longStation,
    'aliases': <String>[],
    'attachments': <String>[],
    'increment': null,
    'unit': 'kg',
    'moves': [
      {'exercise': 'Single-arm cable lateral raise', 'movement': 'shoulders'},
    ],
  },
];

Json _item(String id, String exercise, [Json more = const {}]) => {
  'id': id,
  'exercise': exercise,
  'station': 'Tower B',
  'attachment': 'Wrist handles',
  'movement': 'shoulders',
  ...more,
};

final _targets = [
  for (final reps in [12, 12, 10]) {'weight': 10, 'unit': 'kg', 'reps': reps},
];

/// A guided workout with a saved routine and two stations.
MemoryStore _training({Json plan = const {}, String note = ''}) {
  final lines = [
    if (note.isNotEmpty)
      for (final (i, text) in note.split('\n').indexed)
        {'id': 'line-$i', 'revision': 1, 'text': text},
  ];
  final items = [
    _item('one', 'Single-arm cable lateral raise', plan),
    _item('two', 'Triceps pushdown with rope'),
  ];
  return MemoryStore(liftNotes())
    ..docs['settings/gym'] = {'stations': _stations}
    ..docs['routines/upper'] = {
      'name': 'Upper body and shoulders',
      'items': items,
      'source': '',
    }
    ..docs['state/draft'] = {
      'id': 'draft',
      'items': plan.isEmpty && note.isNotEmpty ? <Json>[] : items,
      'activeId': plan.isEmpty && note.isNotEmpty ? null : 'one',
      'busy': <String>[],
      'started': day(20),
      'lines': lines,
      'annotations': annotateLines(lines, defaultRules, {}),
      'observations': <Json>[],
    };
}

/// A guided exercise with three earlier sessions to compare with.
MemoryStore _lift([Json plan = const {}]) =>
    _training(plan: {'exercise': 'Cable raise', 'attachment': '', ...plan})
      ..docs['settings/gym'] = {
        'stations': [
          {..._stations.first, 'attachments': <String>[]},
          _stations.last,
        ],
      };

ConnectionSession _session({
  Future<void> Function()? pending,
  Future<void> Function()? restart,
}) {
  final session = ConnectionSession(
    record: ConnectionRecord.connect(null, fixtureConfig).markJournalOpened(),
    save: (_) async {},
    waitForPendingWrites: pending ?? () => Completer<void>().future,
    restart: restart ?? () async {},
  );
  addTearDown(session.dispose);
  return session;
}

/// Today with a rest whose clock stands still, so that its digits do too.
Future<void> _rest(
  Stage s, {
  bool typing = false,
  bool alerts = true,
  bool done = false,
  Object? problem,
}) async {
  var now = 0;
  mockRest(
    s.t,
    deadline: problem == null && alerts ? 48000 : 0,
    alerts: alerts,
    problem: problem,
  );
  final note = TextEditingController(
    text: typing || done ? 'Cable raise tower B 10kg 12rps' : '',
  );
  addTearDown(note.dispose);
  final store = MemoryStore(liftNotes());
  await s.show(
    JournalShell(
      store: store,
      records: () => Stream.value([]),
      refresh: () {},
      profile: const SizedBox(),
      today: RestTimer(
        owner: 'owner',
        session: 'session',
        now: () => now,
        onStart: () {},
        builder: (rest) => TodayEditor(
          note: note,
          onChanged: (_) {},
          onFinish: () {},
          onRoutine: () {},
          onContext: () {},
          onNext: () {},
          rest: rest,
          exercise: 'Single-arm cable lateral raise',
          target: '10 kg × 12',
          position: '3 of 12',
          next: 'Triceps pushdown with rope',
          guidance: PlanPanel(
            item: _item('one', 'Single-arm cable lateral raise', {
              'targets': _targets,
              'cursor': 1,
            }),
            store: store,
            records: liftNotes(),
            gym: _stations,
            onChange: (_) {},
            onSwap: () {},
            rest: rest,
          ),
          details: const SizedBox(),
        ),
      ),
    ),
  );
  if (typing) await s.keyboard(_fields(TextField));
  if (done) {
    now = 48000;
    await s.t.pump(const Duration(milliseconds: 250));
    await s.wait();
  }
}

const _refusal = 'permission-denied';

/// Suggests the other station.
class _Suggest implements Decider {
  const _Suggest();
  @override
  Future<Decision> decide(DecisionRequest request) async => Decision({
    'fits': YesNoAnswer(.9),
    'replacement': ChoiceAnswer('long/0', .8),
  }, 'jev-1.14.0');
}

class _Transfer extends Download {
  _Transfer(super.release);
  final finish = Completer<File>();
  late void Function(int, int?) report;
  @override
  Future<File> fetch(void Function(int, int?) progress, {File? target}) {
    report = progress;
    return finish.future;
  }
}

/// The App updates page of a public build. It offers a [newer] release.
Future<_Transfer Function()> _updates(
  Stage s, {
  bool newer = true,
  bool training = false,
  Future<Release?>? answer,
}) async {
  final messenger = s.t.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    updatesChannel,
    (call) async => switch (call.method) {
      'startup' || 'allowed' => false,
      'state' => {'installed': 8, 'attempt': 0, 'skip': 0},
      'verify' => true,
      _ => null,
    },
  );
  addTearDown(() => messenger.setMockMethodCallHandler(updatesChannel, null));
  s.t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  late _Transfer job;
  final checks = Checks(
    enabled: true,
    now: () => DateTime.utc(2026),
    reader: (_) =>
        answer ??
        Future.value(
          newer
              ? const Release(
                  '1.2.3',
                  9,
                  'Imports, connected workouts and settings now match the rest '
                      'of the journal.',
                )
              : null,
        ),
  );
  await s.show(
    UpdateHost(
      checks: checks,
      createDownload: (release) => job = _Transfer(release),
      child: Builder(
        builder: (context) {
          UpdateHost.of(context)!.workout = () => training;
          return const AppUpdates();
        },
      ),
    ),
    settle: answer == null,
  );
  return () => job;
}

/// Every Flutter surface of the inventory that has no narrow golden of its
/// own, by golden name. Each opens its surface and leaves it on screen.
final surfaces = <String, Future<void> Function(Stage)>{
  // Launch, setup and sign-in.
  'launch-invalid-build': (s) =>
      s.show(const InvalidBuild(ConfigProblem.malformed())),
  'launch-connecting': (s) =>
      s.show(Connecting(connection: Completer<void>().future), settle: false),
  'launch-failed': (s) async {
    final failed = Future<void>.error(StateError('offline'))..ignore();
    await s.show(Connecting(connection: failed));
  },
  'startup-connecting': (s) => s.show(
    Startup(
      journal: (_) => const SizedBox(),
      load: () async => Saved(ConnectionRecord.connect(null, fixtureConfig)),
      save: (_) async {},
      connect: (_) => Completer<void>().future,
      legacy: () async => false,
    ),
    settle: false,
  ),
  'startup-failed': (s) => s.show(
    (Harness(saved: Saved(ConnectionRecord.connect(null, fixtureConfig)))
          ..connectError = FirebaseException(plugin: 'core', code: 'offline'))
        .startup,
    height: 900,
  ),
  'startup-unreadable': (s) =>
      s.show(Harness(saved: const Unreadable()).startup, height: 900),
  'startup-cleaning': (s) => s.show(
    Startup(
      journal: (_) => const SizedBox(),
      load: () async => Saved(
        ConnectionRecord.connect(
          null,
          fixtureConfig,
        ).markJournalOpened().beginDisconnect(),
      ),
      save: (_) async {},
      cleanup: (_) => Completer<void>().future,
      legacy: () async => false,
    ),
    settle: false,
  ),
  'startup-cleanup-failed': (s) => s.show(
    (Harness(
      saved: Saved(
        ConnectionRecord.connect(
          null,
          fixtureConfig,
        ).markJournalOpened().beginDisconnect(),
      ),
    )..cleanupError = Exception('busy')).startup,
  ),
  'migration-moving': (s) async {
    final launch = Harness()
      ..compiled = fixtureConfig
      ..sync = Completer<void>();
    await s.show(launch.startup);
    await s.tap('Start the move', settle: false);
  },
  'migration-complete': (s) async {
    await s.show((Harness()..compiled = fixtureConfig).startup);
    await s.tap('Start the move');
  },
  'setup-start': (s) => _setup(s),
  'setup-disconnected': (s) => _setup(
    s,
    notice: 'Pawisdom is disconnected. Connect a Firebase project to continue.',
  ),
  'setup-finding': (s) async {
    await _setup(
      s,
      discovery: Completer<(DiscoverySession, List<FirebaseProject>)>().future,
    );
    await s.tap('Find my projects with Google', settle: false);
  },
  'setup-no-projects': (s) async {
    await _setup(s, api: FakeApi()..projects([[]]));
    await s.tap('Find my projects with Google');
  },
  'setup-refused': (s) async {
    await _setup(s, deny: true);
    await s.tap('Find my projects with Google');
  },
  'setup-file-problem': (s) async {
    await _setup(s, file: '{}');
    await s.tap('Choose google-services.json');
  },
  'setup-projects': (s) async {
    await _setup(s);
    await s.tap('Find my projects with Google');
  },
  'setup-confirm': (s) async {
    await _setup(s);
    await s.tap('Find my projects with Google');
    await s.tap('My journal');
  },
  'setup-not-saved': (s) async {
    await _setup(s, save: () async => throw StateError('disk'));
    await s.tap('Find my projects with Google');
    await s.tap('My journal');
    await s.tap('Connect');
  },
  'sign-in-busy': (s) async {
    await s.show(SignIn(auth: FakeAuth()..answer = Completer()));
    await s.type(_fields(TextField).first, 'paw@example.com');
    await s.type(_fields(TextField).last, 'password');
    s.unfocus();
    await s.tap('Sign in', settle: false);
  },
  'sign-in-problem': (s) async {
    await s.show(
      ConnectionScope(
        session: _session(),
        child: SignIn(
          auth: FakeAuth()
            ..failure = FirebaseAuthException(code: 'network-request-failed'),
        ),
      ),
      height: 1000,
    );
    await s.type(_fields(TextField).first, 'paw@example.com');
    await s.type(_fields(TextField).last, 'password');
    s.unfocus();
    await s.tap('Sign in');
  },
  'sign-in-create': (s) async {
    await s.show(SignIn(auth: FakeAuth()), height: 900);
    await s.tap('Create an account');
    await s.tap('Create account');
  },
  'disconnect-checking': (s) async {
    final session = _session();
    unawaited(session.disconnect());
    await s.show(Disconnecting(session: session), settle: false);
  },
  'disconnect-restart-failed': (s) async {
    final session = _session(
      pending: () async {},
      restart: () async => throw StateError('restart'),
    );
    unawaited(session.disconnect());
    await s.show(
      ListenableBuilder(
        listenable: session,
        builder: (_, _) => Disconnecting(session: session),
      ),
      settle: false,
    );
    await s.wait();
  },
  'disconnect-refused': (s) async {
    final session = _session(
      pending: () async => throw TimeoutException('offline'),
    );
    unawaited(session.disconnect());
    await s.show(
      ConnectionScope(
        session: session,
        child: SignIn(auth: FakeAuth()),
      ),
      height: 1100,
    );
  },

  // Today and its dialogs.
  'today-opening': (s) => s.journal(
    MemoryStore()..reads = (path) => path == 'state/draft' ? silence() : null,
    settle: false,
  ),
  'today-failed': (s) => s.journal(
    MemoryStore()
      ..reads = (path) => path == 'state/draft' ? Stream.error(_refusal) : null,
  ),
  'today-blank': (s) => s.journal(MemoryStore()),
  'today-written': (s) => s.journal(
    _training(note: 'Cable raise tower B 10kg 13,12,12rps (easy)\nPlank'),
    height: 1100,
  ),
  'today-guided': (s) => s.journal(_training(), height: 900),
  'today-sets': (s) => s.journal(
    _training(plan: {'targets': _targets, 'cursor': 1}),
    height: 900,
  ),
  'today-rest': (s) => _rest(s),
  'today-rest-typing': (s) => _rest(s, typing: true),
  'today-rest-complete': (s) => _rest(s, done: true),
  'today-alerts-off': (s) => _rest(s, alerts: false),
  'today-timer-failed': (s) => _rest(s, problem: StateError('gone')),
  'today-routines': (s) async {
    final store = _training(note: 'Plank');
    await s.journal(store);
    await s.tap('Choose routine');
  },
  'routine-invalid': (s) async {
    await s.show(
      RoutineEditor(store: MemoryStore(), gym: const [], browse: true),
    );
    await s.tap('Review exercises');
  },
  'plan-proposal': (s) => s.journal(_lift(), height: 1000),
  'plan-revision': (s) => s.journal(
    _lift({'targets': _targets, 'cursor': 1, 'hardProposal': true}),
    height: 1000,
  ),
  'plan-complete': (s) =>
      s.journal(_lift({'targets': _targets, 'cursor': 3}), height: 1000),
  'last-time': (s) async {
    await s.journal(_lift());
    await s.press(find.byTooltip('Exercise options'));
    await s.tap('Last time');
  },
  'plan-unavailable': (s) => s.journal(
    _lift()
      ..reads = (path) => path == 'sessions' ? Stream.error(_refusal) : null,
    height: 900,
  ),
  'exercise-options': (s) async {
    await s.journal(_training(), height: 900);
    await s.press(find.byTooltip('Exercise options'));
  },
  'starting-targets': (s) async {
    await s.journal(_training());
    await s.press(find.byTooltip('Exercise options'));
    await s.tap('Enter starting targets');
    await s.type(_fields(TextField).last, '10 for 12');
    await s.tap('Use starting targets');
  },
  'swap': (s) async {
    await s.journal(_training());
    await s.press(find.byTooltip('Exercise options'));
    await s.tap('Swap exercise');
  },
  'swap-suggestion': (s) async {
    final before = decider;
    decider = const _Suggest();
    addTearDown(() => decider = before);
    await s.journal(_lift(), height: 900);
    await s.press(find.byTooltip('Exercise options'));
    await s.tap('Swap exercise');
    await s.tap('Suggest substitute');
  },
  'observation': (s) async {
    await s.journal(_training(note: 'Cable raise tower B 10kg 12rps'));
    await s.tap('Context');
    await s.tap('Add');
  },
  'rest-duration': (s) async {
    await s.journal(MemoryStore());
    await s.press(
      find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == 'Rest duration',
      ),
    );
    await s.keyboard(_fields());
    await s.type(_fields(), '0');
    await s.tap('Save');
  },
  'shorthand': (s) async {
    await s.journal(MemoryStore(), tab: 'Profile');
    await s.tap('Personal shorthand');
  },
  'shorthand-invalid': (s) async {
    await s.journal(MemoryStore(), tab: 'Profile');
    await s.tap('Personal shorthand');
    await s.type(_fields().first, 'none');
    await s.tap('Save rules');
  },
  'correct-invalid': (s) async {
    await s.journal(_training(note: 'Cable raise tower B 10kg 12rps'));
    await s.press(find.byTooltip('Correct interpretation'));
    await s.type(_fields().at(3), '10 for 12');
    await s.tap('Confirm');
  },
  'correct-interpretation': (s) async {
    await s.journal(
      _training(note: 'Cable raise tower B 10kg 13,12,12rps (easy)'),
      height: 1100,
    );
    await s.press(find.byTooltip('Correct interpretation'));
  },
  'finish': (s) async {
    await s.journal(_training(note: 'Cable raise tower B 10kg 12rps'));
    await s.tap('Finish', settle: false);
    await s.t.pump(kDoubleTapTimeout);
    await s.wait();
  },
  'finish-offline': (s) async {
    final store = _training(note: 'Cable raise tower B 10kg 12rps')
      ..offline = true;
    await s.journal(store);
    await s.tap('Finish', settle: false);
    await s.t.pump(kDoubleTapTimeout);
    await s.tap('Finish workout', settle: false);
  },

  // History, records and Progress.
  'history-loading': (s) => s.journal(
    MemoryStore()..reads = (path) => path == 'sessions' ? silence() : null,
    tab: 'History',
    settle: false,
  ),
  'history-empty': (s) => s.journal(MemoryStore(), tab: 'History'),
  'history-failed': (s) => s.journal(
    MemoryStore()
      ..reads = (path) => path == 'sessions' ? Stream.error(_refusal) : null,
    tab: 'History',
  ),
  'history-mixed': (s) => openShell(
    s.t,
    () => Stream.value(mixedRecords()),
    tab: 'History',
    brightness: s.mode,
    narrow: true,
    height: 1700,
  ),
  'progress-empty': (s) => s.journal(MemoryStore(), tab: 'Progress'),
  'record-full': (s) => s.record('full', height: 2600),
  'record-pickleball': (s) => s.record('pickleball', height: 1400),
  'record-loading': (s) async {
    await s.show(
      SessionDetail(store: MemoryStore()..reads = (_) => silence(), id: 'full'),
      settle: false,
    );
  },
  'record-missing': (s) => s.record('gone'),
  'record-heart-rate': (s) async {
    int at(int second) =>
        DateTime(2026, 12, 19, 18, 0, second).millisecondsSinceEpoch;
    final store = MemoryStore([pickleball])
      ..docs['sessions/pickleball/pulse/0'] = {
        'samples': [
          for (final (second, bpm) in [(5, 98), (9, 131), (14, 164)])
            {'at': at(second), 'bpm': bpm},
        ],
      };
    await openRecord(
      s.t,
      store,
      'pickleball',
      brightness: s.mode,
      narrow: true,
    );
    await s.tap('98–164 BPM');
  },
  'record-label': (s) async {
    await s.record('pickleball');
    await s.tap('Edit activity label');
    await s.keyboard(_fields());
    await s.type(_fields(), '');
    await s.tap('Save');
  },
  'record-remove': (s) async {
    await s.record('pickleball');
    await s.tap('Remove connected workout');
  },
  'record-recovery': (s) async {
    await s.record('full');
    await s.tap('Add recovery note');
    await s.keyboard(_fields());
    await s.type(_fields(), 'Shoulders were tight until the evening');
  },

  // Profile and its screens.
  'profile': (s) => s.journal(MemoryStore(), tab: 'Profile', height: 1300),
  'account-project': (s) => s.show(
    ConnectionScope(
      session: _session(),
      child: AccountProject(store: MemoryStore()),
    ),
  ),
  'routines-empty': (s) =>
      s.show(RoutineEditor(store: MemoryStore(), gym: const [], browse: true)),
  'routines-saved': (s) => s.show(
    RoutineEditor(store: _training(), gym: _stations, browse: true),
    height: 1300,
  ),
  'routine-review': (s) async {
    await s.show(
      RoutineEditor(store: MemoryStore(), gym: _stations, browse: true),
      height: 1900,
    );
    await s.type(
      _fields(TextField).first,
      'Cable raise @ Tower B / rope\nSingle-arm cable lateral raise',
    );
    s.unfocus();
    await s.tap('Review exercises');
  },
  'gym-empty': (s) => s.show(GymProfile(store: MemoryStore())),
  'gym-stations': (s) => s.show(GymProfile(store: _training()), height: 1100),
  'gym-long-name': (s) async {
    await s.show(GymProfile(store: _training()));
    await s.press(find.textContaining(_longStation));
    await s.keyboard(_fields().first);
  },
  'gym-problem': (s) async {
    await s.show(GymProfile(store: _training()));
    await s.press(find.textContaining(_longStation));
    await s.type(_fields().first, 'Tower B');
    await s.tap('Save station');
  },
  'gym-save-failed': (s) async {
    await s.show(GymProfile(store: _training()..interrupt = (_) => _refusal));
    await s.press(find.textContaining(_longStation));
    await s.tap('Save station');
  },
  'import-notes-problem': (s) async {
    await s.show(HistoricalImport(store: MemoryStore()));
    await s.tap('Preview sessions');
  },
  'import-weights-problem': (s) async {
    await s.show(WeightImport(store: MemoryStore()), height: 1100);
    await s.type(_fields(TextField), 'Date,"70');
    s.unfocus();
    await s.tap('Preview CSV');
  },
  'import-weights-mapping': (s) async {
    await s.show(WeightImport(store: MemoryStore()), height: 2600);
    await s.type(_fields(TextField), 'When,Kilos\n2026-01-01,70');
    s.unfocus();
    await s.tap('Preview CSV');
  },
  'import-weights-saved': (s) async {
    await s.show(WeightImport(store: MemoryStore()), height: 1100);
    await s.type(
      _fields(TextField),
      'Date,Weight,Unit\n2026-01-01,70,kg\n2026-01-02,71,kg',
    );
    s.unfocus();
    await s.tap('Preview CSV');
    await s.tap('Save 2 valid readings');
  },
  'health-off': (s) => _health(s, (c) => c.available = true),
  'health-refreshing': (s) => _health(
    s,
    (c) => c
      ..available = true
      ..enabled = true
      ..exercise = true
      ..working = true,
    settle: false,
  ),
  'health-unavailable': (s) => _health(s, (c) => c.available = false),
  'health-denied': (s) => _health(
    s,
    (c) => c
      ..available = true
      ..outcome = JournalStatus.warning
      ..message =
          'Exercise access was not allowed. You can still log workouts by '
          'hand.',
  ),
  'ai-settings-rejected': (s) async {
    await s.show(
      AiSettings(
        store: MemoryStore(),
        checkKey: (_) async => KeyCheck.rejected,
      ),
      height: 1900,
    );
    await s.type(_fields(TextField), 'dummy-key-abcd');
    s.unfocus();
    await s.tap('Save key');
  },
  'ai-settings-saved': (s) async {
    await s.show(
      AiSettings(
        store: MemoryStore(),
        checkKey: (_) async => KeyCheck.accepted,
      ),
      height: 1900,
    );
    await s.type(_fields(TextField), 'dummy-key-abcd');
    s.unfocus();
    await s.tap('Save key');
  },
  'ai-settings-remove': (s) async {
    await s.show(
      AiSettings(
        store: MemoryStore()
          ..docs['settings/ai'] = {jevKeyField: 'dummy-key-abcd'},
        checkKey: (_) async => KeyCheck.accepted,
      ),
      height: 1900,
    );
    await s.press(find.textContaining('Remove'));
  },
  'app-updates': (s) => _updates(s, newer: false),
  'update-checking': (s) => _updates(s, answer: Completer<Release?>().future),
  'update-current': (s) async {
    await _updates(s, newer: false);
    await s.tap('Check for updates');
  },
  'update-failed': (s) async {
    await _updates(
      s,
      answer: Future<Release?>.error(StateError('offline'))..ignore(),
    );
    await s.tap('Check for updates');
  },
  'update-waiting': (s) async {
    await _updates(s, training: true);
    await s.tap('View update details');
  },
  'update-offer': _updates,
  'update-download': (s) async {
    final job = await _updates(s);
    await s.tap('Download', settle: false);
    job().report(3 << 20, 8 << 20);
    await s.wait();
  },
  'update-permission': (s) async {
    final job = await _updates(s);
    await s.tap('Download', settle: false);
    job().finish.complete(File('fixture'));
    await s.wait();
    await s.wait();
    await s.tap('Install', settle: false);
  },
  'update-stopped': (s) async {
    final job = await _updates(s);
    await s.tap('Download', settle: false);
    job().finish.complete(File('fixture'));
    await s.wait();
    await s.wait();
    await s.tap('Install', settle: false);
    await s.tap('Cancel');
  },
};

Future<void> _setup(
  Stage s, {
  bool deny = false,
  String? file,
  String? notice,
  FakeApi? api,
  Future<(DiscoverySession, List<FirebaseProject>)>? discovery,
  Future<void> Function()? save,
}) => s.show(
  Setup(
    notice: notice,
    onConfirmed: (_) async => save?.call(),
    pickFile: () async => file,
    startDiscovery: () =>
        discovery ??
        DiscoverySession.start(
          FakeAuthorizer(deny: deny),
          fetch: (api ?? (FakeApi()..standard())).fetch,
        ),
  ),
  height: 1500,
);

Future<void> _health(
  Stage s,
  void Function(ConnectedWorkouts) state, {
  bool settle = true,
}) async {
  final connection = ConnectedWorkouts(MemoryStore());
  addTearDown(connection.dispose);
  state(connection);
  await s.show(
    HealthSettings(connection: connection),
    height: 1100,
    settle: settle,
  );
}
