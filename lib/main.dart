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
import 'session_records.dart';
import 'health.dart';
import 'profile.dart';
import 'journal_shell.dart';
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
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              "This build's Firebase configuration is invalid: $problem",
            ),
          ),
        ),
      );
    }
    return Startup(journal: (_) => const AuthGate(), compiled: compiled);
  }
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
          return Scaffold(
            appBar: AppBar(
              title: const Text('Pawisdom'),
              actions: const [UpdateSettings()],
            ),
            body: const SafeArea(
              child: Center(
                child: Text(
                  'Firebase configuration is unavailable. Check the project settings for this build.',
                ),
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Pawisdom'),
              actions: const [UpdateSettings()],
            ),
            body: const Center(child: CircularProgressIndicator()),
          );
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
          return Scaffold(
            appBar: AppBar(
              title: const Text('Pawisdom'),
              actions: const [UpdateSettings()],
            ),
            body: const Center(child: CircularProgressIndicator()),
          );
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
  late final records = sessionRecords(store);
  late final connection = ConnectedWorkouts(store);

  @override
  void dispose() {
    connection.dispose();
    super.dispose();
  }

  // Scope all detail routes to this account and connection generation.
  @override
  Widget build(BuildContext context) => NavigatorPopHandler<Object?>(
    onPopWithResult: (result) => navigator.currentState?.pop(result),
    child: Navigator(
      key: navigator,
      onGenerateRoute: (_) => MaterialPageRoute(
        builder: (_) => JournalShell(
          store: store,
          records: records,
          refresh: connection.refresh,
          today: LiveNote(store: store),
          profile: Profile(store: store, connection: connection),
        ),
      ),
    ),
  );

  final navigator = GlobalKey<NavigatorState>();
}
