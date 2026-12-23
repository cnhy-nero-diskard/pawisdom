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

class Profile extends StatefulWidget {
  const Profile({
    super.key,
    required this.store,
    required this.connection,
    this.selected = false,
  });
  final JournalStore store;
  final ConnectedWorkouts connection;
  final bool selected;

  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  bool? opening;
  int navigation = 0;

  @override
  void didUpdateWidget(Profile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) navigation++;
  }

  Future<void> training({required bool routines}) async {
    final route = ModalRoute.of(context);
    if (opening != null ||
        !widget.selected ||
        route == null ||
        !route.isCurrent) {
      return;
    }
    final action = navigation;
    setState(() => opening = routines);
    final ref = widget.store.owner
        .collection('settings')
        .doc(routines ? 'gym' : 'rules');
    final name = routines ? 'gym equipment' : 'shorthand';
    final unread = journalFailure(context, 'Could not open your $name');
    final unsaved = journalFailure(context, 'Could not save your $name');
    try {
      final data = (await ref.get()).data();
      if (!mounted ||
          action != navigation ||
          !widget.selected ||
          !route.isCurrent) {
        return;
      }
      setState(() => opening = null);
      if (routines) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => RoutineEditor(
              store: widget.store,
              gym: List<Json>.from(data?['stations'] ?? []),
              browse: true,
            ),
          ),
        );
      } else {
        final next = await editRules(context, {...defaultRules, ...?data});
        if (next != null &&
            mounted &&
            action == navigation &&
            widget.selected) {
          unawaited(widget.store.writer.set(ref, next).catchError(unsaved));
        }
      }
    } catch (e) {
      if (mounted &&
          action == navigation &&
          widget.selected &&
          route.isCurrent) {
        unread(e);
      }
    } finally {
      if (mounted) setState(() => opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget entry(String label, IconData icon, VoidCallback? open) => Column(
      children: [
        const Divider(height: 1),
        JournalRow(label, icon: icon, onPressed: open),
      ],
    );
    Widget trainingEntry(String label, IconData icon, bool routines) => entry(
      opening == routines ? '$label · Loading…' : label,
      icon,
      opening == null ? () => training(routines: routines) : null,
    );
    void push(Widget screen) => Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        const JournalHeading('Training'),
        trainingEntry('Routines', Icons.assignment_outlined, true),
        entry(
          'Gym equipment',
          Icons.fitness_center,
          () => push(GymProfile(store: widget.store)),
        ),
        trainingEntry('Personal shorthand', Icons.edit_outlined, false),
        const JournalHeading('Data'),
        entry('Connected workouts', Icons.link, () {
          widget.connection.status();
          push(HealthSettings(connection: widget.connection));
        }),
        entry(
          'Import workout notes',
          Icons.download_outlined,
          () => push(HistoricalImport(store: widget.store)),
        ),
        entry(
          'Import weigh-ins',
          Icons.monitor_weight_outlined,
          () => push(WeightImport(store: widget.store)),
        ),
        const JournalHeading('Settings'),
        entry(
          'AI settings',
          Icons.auto_awesome_outlined,
          () => push(AiSettings(store: widget.store)),
        ),
        entry('App updates', Icons.sync, () => push(const AppUpdates())),
        entry(
          'Account and project',
          Icons.person_outline,
          () => push(AccountProject(store: widget.store)),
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
