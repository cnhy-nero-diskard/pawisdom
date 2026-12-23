import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter/foundation.dart';

import 'updates/settings.dart';
import 'updates/checks.dart';
import 'account.dart';
import 'connection/config.dart';
import 'connection/generation.dart';
import 'connection/services.dart';
import 'connection/session.dart';
import 'connection/startup.dart';
import 'entry_page.dart';
import 'session_records.dart';
import 'health.dart';
import 'profile.dart';
import 'journal_components.dart';
import 'journal_motion.dart';
import 'journal_shell.dart';
import 'rest_timer.dart';
import 'journal_store.dart';
import 'live_note.dart';
import 'journal_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerJournalFonts();
  runApp(const WorkoutJournal());
}

class WorkoutJournal extends StatelessWidget {
  const WorkoutJournal({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pawisdom',
      theme: journalTheme(Brightness.light),
      darkTheme: journalTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => JournalMotion(child: child!),
      // Emulator mode is resolved before any saved configuration.
      home: UpdateHost(
        checks: Checks(
          enabled:
              kReleaseMode &&
              !useEmulators &&
              const String.fromEnvironment('FIREBASE_PROJECT_ID').isEmpty,
        ),
        child: useEmulators
            ? Connecting(connection: connectEmulators())
            : _startup(),
      ),
    );
  }

  /// A personal build is a transition build: it carries the configuration
  /// it offers to migrate. A public build carries none.
  static Widget _startup() {
    final ClientConfig? compiled;
    try {
      compiled = compiledConfig;
    } on ConfigProblem catch (problem) {
      return InvalidBuild(problem);
    }
    return Startup(journal: (_) => const AuthGate(), compiled: compiled);
  }
}

/// Shown when the build carries a configuration it can't use.
class InvalidBuild extends StatelessWidget {
  const InvalidBuild(this.problem, {super.key});
  final ConfigProblem problem;

  @override
  Widget build(BuildContext context) => EntryPage(
    children: [
      const JournalHeading('This build cannot connect'),
      JournalNotice(
        JournalStatus.error,
        '$problem Install a build with a valid Firebase configuration.',
      ),
    ],
  );
}

/// Starts the emulators' fixed configuration.
class Connecting extends StatelessWidget {
  const Connecting({super.key, required this.connection});
  final Future<void> connection;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: connection,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const EntryPage(
            children: [
              JournalHeading('Could not connect'),
              JournalNotice(
                JournalStatus.error,
                'Firebase configuration is unavailable. Check the project settings for this build.',
              ),
            ],
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const EntryPage.loading();
        }
        return const AuthGate();
      },
    );
  }
}

/// Journal sign-in is separate from setup: each project has its own accounts.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key, this.authState});

  final Stream<User?>? authState;

  @override
  Widget build(BuildContext context) {
    final session = ConnectionScope.maybeOf(context);
    // Disconnect unmounts the journal, which cancels its timers, listeners
    // and model work before pending writes are checked.
    if (session != null && session.closed) {
      return Disconnecting(session: session);
    }
    final generation = session?.generation;
    return StreamBuilder<User?>(
      stream: authState ?? services.auth.authStateChanges(),
      builder: (context, auth) {
        if (auth.connectionState == ConnectionState.waiting) {
          return const EntryPage.loading();
        }
        final user = auth.data;
        return user == null
            ? const SignIn()
            : JournalHome(
                key: ValueKey((user.uid, session?.projectId, generation)),
                uid: user.uid,
                generation: generation,
              );
      },
    );
  }
}

class JournalHome extends StatefulWidget {
  const JournalHome({super.key, required this.uid, this.generation});
  final String uid;

  /// The connection generation this journal writes with.
  final Generation? generation;

  @override
  State<JournalHome> createState() => _JournalHomeState();
}

class _JournalHomeState extends State<JournalHome> {
  late final store = JournalStore(widget.uid, generation: widget.generation);
  late final connection = ConnectedWorkouts(store);

  @override
  void dispose() {
    connection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RestAnnouncementScope(
    visible: ModalRoute.isCurrentOf(context) != false,
    child: routes,
  );

  final navigator = GlobalKey<NavigatorState>();

  // Scope all detail routes to this account and connection generation. Built
  // once, so that a dialog over the journal doesn't rebuild every route.
  late final routes = NavigatorPopHandler<Object?>(
    onPopWithResult: (result) => navigator.currentState?.pop(result),
    child: Navigator(
      key: navigator,
      onGenerateRoute: (_) => MaterialPageRoute(
        builder: (_) => JournalShell(
          store: store,
          records: () => sessionRecords(store),
          refresh: connection.refresh,
          today: LiveNote(store: store),
          profileBuilder: (selected) =>
              Profile(store: store, connection: connection, selected: selected),
        ),
      ),
    ),
  );
}
