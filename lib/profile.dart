import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'ai_settings.dart';
import 'connection/services.dart';
import 'connection/session.dart';
import 'gym.dart';
import 'health.dart';
import 'import_notes.dart';
import 'interpretation.dart';
import 'journal_components.dart';
import 'journal_store.dart';
import 'rest_timer.dart';
import 'review.dart';
import 'routine.dart';
import 'updates/settings.dart';
import 'weights.dart';

class Profile extends StatelessWidget {
  const Profile({super.key, required this.store, required this.connection});
  final JournalStore store;
  final ConnectedWorkouts connection;

  Future<void> training(BuildContext context, {required bool routines}) async {
    final ref = store.owner
        .collection('settings')
        .doc(routines ? 'gym' : 'rules');
    final name = routines ? 'gym equipment' : 'shorthand';
    final unread = journalFailure(context, 'Could not open your $name');
    final unsaved = journalFailure(context, 'Could not save your $name');
    try {
      final data = (await ref.get()).data();
      if (!context.mounted) return;
      if (routines) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => RoutineEditor(
              store: store,
              gym: List<Json>.from(data?['stations'] ?? []),
              browse: true,
            ),
          ),
        );
      } else {
        final next = await editRules(context, {...defaultRules, ...?data});
        if (next != null && context.mounted) {
          unawaited(store.writer.set(ref, next).catchError(unsaved));
        }
      }
    } catch (e) {
      unread(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
    Widget entry(String label, IconData icon, VoidCallback open) => Column(
      children: [
        const Divider(height: 1),
        JournalRow(label, icon: icon, onPressed: open),
      ],
    );
    void push(Widget screen) => Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
        heading('Training'),
        entry(
          'Routines',
          Icons.assignment_outlined,
          () => training(context, routines: true),
        ),
        entry(
          'Gym equipment',
          Icons.fitness_center,
          () => push(GymProfile(store: store)),
        ),
        entry(
          'Personal shorthand',
          Icons.edit_outlined,
          () => training(context, routines: false),
        ),
        heading('Data'),
        entry('Connected workouts', Icons.link, () {
          connection.status();
          push(HealthSettings(connection: connection));
        }),
        entry(
          'Import workout notes',
          Icons.download_outlined,
          () => push(HistoricalImport(store: store)),
        ),
        entry(
          'Import weigh-ins',
          Icons.monitor_weight_outlined,
          () => push(WeightImport(store: store)),
        ),
        heading('Settings'),
        entry(
          'AI settings',
          Icons.auto_awesome_outlined,
          () => push(AiSettings(store: store)),
        ),
        entry('App updates', Icons.sync, () => push(const AppUpdates())),
        entry(
          'Account and project',
          Icons.person_outline,
          () => push(AccountProject(store: store)),
        ),
      ],
    );
  }
}

class AccountProject extends StatelessWidget {
  const AccountProject({super.key, required this.store});
  final JournalStore store;
  @override
  Widget build(BuildContext context) {
    final session = ConnectionScope.maybeOf(context);
    return Scaffold(
      appBar: AppBar(title: const JournalFit('Account and project')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          if (session != null) ...[
            const JournalHeading('Firebase project'),
            SelectableText(session.projectId),
          ],
          const JournalHeading('Account'),
          JournalRow(
            'Sign out',
            icon: Icons.logout,
            onPressed: () async {
              if (session == null) {
                await services.auth.signOut();
              } else if (!await session.signOut(services.auth.signOut)) {
                return;
              }
              await RestTimer.clear(store.localKey, '');
            },
          ),
          if (session != null)
            JournalRow(
              'Disconnect project',
              icon: Icons.link_off,
              onPressed: () => confirmDisconnect(context, session),
            ),
        ],
      ),
    );
  }
}
