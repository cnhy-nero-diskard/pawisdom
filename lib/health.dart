import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'failure.dart';
import 'interpretation.dart';
import 'journal_components.dart';
import 'journal_store.dart';

String connectedId(String origin, String sourceId) =>
    'health_${base64Url.encode(utf8.encode(jsonEncode([origin, sourceId]))).replaceAll('=', '')}';

class ConnectedWorkouts extends ChangeNotifier {
  ConnectedWorkouts(this.store);
  final JournalStore store;
  static const channel = MethodChannel('fitness_journal/health');
  bool enabled = false,
      available = false,
      exercise = false,
      heart = false,
      working = false,
      closed = false;
  int generation = 0;

  /// The result of the last action, and what kind of result it is.
  String? message;
  JournalStatus outcome = JournalStatus.success;

  Future<T?> invoke<T>(String method, [Json extra = const {}]) =>
      channel.invokeMethod<T>(method, {'owner': store.localKey, ...extra});
  void changed() {
    if (!closed) notifyListeners();
  }

  static const _manual = 'You can still log activities in Today.';

  void _report(JournalStatus status, String text) {
    outcome = status;
    message = text;
  }

  void _denied() => _report(
    JournalStatus.warning,
    'Exercise access is not allowed. Allow it in Health Connect, or turn on '
    'the import to be asked again. $_manual',
  );

  /// Tells a lost permission, no connection and a failed read apart.
  void _failed(Object error) => switch (error) {
    PlatformException(code: 'permission') => _denied(),
    PlatformException() => _report(
      JournalStatus.error,
      'Health Connect could not be read. Try again. $_manual',
    ),
    FirebaseException(code: 'unavailable') => _report(
      JournalStatus.warning,
      'You are offline. Reconnect, then refresh. $_manual',
    ),
    _ => _report(
      JournalStatus.error,
      'Connected workouts could not be saved. Try again. $_manual',
    ),
  };

  @override
  void dispose() {
    closed = true;
    generation++;
    super.dispose();
  }

  Future<void> status() async {
    try {
      final s = await invoke<Map>('status') ?? {};
      if (closed) return;
      available = s['available'] == true;
      enabled = s['enabled'] == true;
      exercise = s['exercise'] == true;
      heart = s['heart'] == true;
    } on PlatformException catch (e) {
      _failed(e);
      available = false;
    }
    changed();
  }

  /// Repeats a failed access check.
  Future<void> checkAgain() {
    message = null;
    return status();
  }

  Future<void> toggle(bool value) async {
    generation++;
    message = null;
    if (!value) {
      enabled = false;
      changed();
    }
    try {
      if (value) {
        await invoke('requestExercise');
        await status();
        if (closed || !exercise) {
          if (available) _denied();
          changed();
          return;
        }
      }
      await invoke('enable', {'value': value});
      await status();
      if (value && !closed) await refresh();
    } on PlatformException catch (e) {
      _failed(e);
      changed();
    }
  }

  Future<void> allowHeart() async {
    try {
      await invoke('requestHeart');
      await status();
      await refresh();
    } on PlatformException catch (e) {
      _failed(e);
      changed();
    }
  }

  Future<void> refresh() async {
    if (working || closed) return;
    final version = generation;
    working = true;
    message = null;
    changed();
    try {
      await status();
      if (version != generation || closed || !enabled || !available) return;
      if (!exercise) {
        _denied();
        return;
      }
      final rows = await invoke<List>('read') ?? [];
      for (final raw in rows) {
        if (version != generation || closed || !enabled) return;
        await save(Map<String, dynamic>.from(raw as Map), version);
      }
      if (!closed && version == generation) {
        rows.isEmpty
            ? _report(
                JournalStatus.empty,
                'Health Connect has no completed workouts yet. Finish one in '
                'a connected app, then refresh.',
              )
            : _report(
                JournalStatus.success,
                'Refreshed ${rows.length} connected '
                '${rows.length == 1 ? 'workout' : 'workouts'}.',
              );
      }
    } catch (e) {
      if (!closed) _failed(e);
    } finally {
      working = false;
      changed();
    }
  }

  Future<void> save(Json row, int version) async {
    final ref = store.sessions.doc(connectedId(row['origin'], row['sourceId']));
    final samples = List<Map>.from(row['samples'] ?? []);
    await store.writer.transaction((t) async {
      final current = (await t.get(ref)).data() ?? {};
      if (current['removed'] == true ||
          closed ||
          version != generation ||
          !enabled) {
        return;
      }
      final data = <String, dynamic>{
        'kind': 'connected',
        'source': 'Health Connect',
        'origin': row['origin'],
        'sourceId': row['sourceId'],
        'date': Timestamp.fromMillisecondsSinceEpoch(row['start']),
        'end': Timestamp.fromMillisecondsSinceEpoch(row['end']),
        'exerciseType': row['type'],
        'sourceTitle': row['title'],
        'activity': row['activity'],
        'durationSeconds': ((row['end'] - row['start']) / 1000).round(),
      };
      data['label'] = current['editedLabel'] ?? row['title'] ?? row['activity'];
      if (row['heartPermitted'] == true) {
        const size = 2500;
        final count = (samples.length / size).ceil();
        final old = current['chunks'] as int? ?? 0;
        for (var i = 0; i < count; i++) {
          t.set(ref.collection('pulse').doc('$i'), {
            'samples': samples.sublist(
              i * size,
              ((i + 1) * size).clamp(0, samples.length),
            ),
          });
        }
        for (var i = count; i < old; i++) {
          t.delete(ref.collection('pulse').doc('$i'));
        }
        data['chunks'] = count;
        data['sampleCount'] = samples.length;
        if (samples.isNotEmpty) {
          final bpm = samples.map((s) => s['bpm'] as int);
          data['heartSummary'] =
              '${bpm.reduce((a, b) => a < b ? a : b)}–${bpm.reduce((a, b) => a > b ? a : b)} BPM';
        } else {
          data['heartSummary'] = null;
        }
      }
      t.set(ref, data, SetOptions(merge: true));
    });
  }
}

Future<void> removeConnected(JournalStore store, String id) async {
  final ref = store.sessions.doc(id);
  await store.writer.transaction((t) async {
    final data = (await t.get(ref)).data();
    if (data == null) return;
    for (var i = 0; i < (data['chunks'] as int? ?? 0); i++) {
      t.delete(ref.collection('pulse').doc('$i'));
    }
    t.set(ref, {
      'kind': 'connected',
      'removed': true,
      'origin': data['origin'],
      'sourceId': data['sourceId'],
    });
  });
}

/// A connected workout's heart-rate range, with its samples on demand.
class HeartDetail extends StatefulWidget {
  const HeartDetail({
    super.key,
    required this.store,
    required this.id,
    required this.data,
  });
  final JournalStore store;
  final String id;
  final Json data;

  @override
  State<HeartDetail> createState() => _HeartDetailState();
}

class _HeartDetailState extends State<HeartDetail> {
  late final pulses = widget.store.sessions
      .doc(widget.id)
      .collection('pulse')
      .snapshots();

  @override
  Widget build(BuildContext context) => JournalDisclosure(
    widget.data['heartSummary'],
    detail: "${widget.data['sampleCount']} heart-rate samples",
    child: StreamBuilder(
      stream: pulses,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return JournalNotice(
            JournalStatus.error,
            failureText(
              'Heart-rate samples could not be loaded',
              snapshot.error!,
              retry: 'open this record again',
            ),
          );
        }
        if (!snapshot.hasData) {
          return const JournalNotice(
            JournalStatus.loading,
            'Heart-rate samples',
          );
        }
        final samples = [
          for (final chunk in snapshot.requireData.docs)
            ...chunk.data()['samples'] as List,
        ]..sort((a, b) => (a['at'] as int).compareTo(b['at']));
        // A long workout has thousands of samples, so they scroll on their own.
        return ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 240),
          child: ListView.builder(
            shrinkWrap: samples.length < 10,
            primary: false,
            itemCount: samples.length,
            itemBuilder: (context, index) {
              final at = DateTime.fromMillisecondsSinceEpoch(
                samples[index]['at'],
              );
              return Text(
                '${at.toIso8601String().substring(11, 19)} · ${samples[index]['bpm']} BPM',
              );
            },
          ),
        );
      },
    ),
  );
}

class HealthSettings extends StatelessWidget {
  const HealthSettings({super.key, required this.connection});
  final ConnectedWorkouts connection;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const JournalFit('Connected workouts')),
    body: ListenableBuilder(
      listenable: connection,
      builder: (context, _) {
        final failed =
            connection.message != null &&
            connection.outcome == JournalStatus.error;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Import completed Health Connect workouts into your private Firebase-backed history.',
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Import connected workouts'),
              value: connection.enabled,
              onChanged: connection.available || connection.enabled
                  ? connection.toggle
                  : null,
            ),
            if (!connection.available) ...[
              // A failed check doesn't mean the device lacks Health Connect.
              if (!failed)
                const JournalNotice(
                  JournalStatus.warning,
                  'Health Connect is unavailable on this device. You can still log activities in Today.',
                ),
            ] else ...[
              const JournalHeading('Access'),
              JournalFact(
                'Exercise sessions',
                connection.exercise ? 'Allowed' : 'Not allowed',
              ),
              JournalFact(
                'Heart rate',
                connection.heart ? 'Allowed' : 'Optional · not allowed',
              ),
              if (connection.enabled && !connection.heart)
                OutlinedButton(
                  style: journalOutline(context),
                  onPressed: connection.allowHeart,
                  child: const Text(
                    'Allow optional heart-rate reads',
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
            if (connection.message case final message?) ...[
              const SizedBox(height: 16),
              JournalNotice(connection.outcome, message),
            ],
            if (connection.enabled) ...[
              const SizedBox(height: 16),
              if (connection.working) ...[
                const JournalProgress('Refreshing workouts'),
                const SizedBox(height: 12),
              ],
              FilledButton(
                style: journalButton(context),
                onPressed: connection.working ? null : connection.refresh,
                child: const Text('Refresh workouts'),
              ),
            ] else if (failed) ...[
              const SizedBox(height: 16),
              FilledButton(
                style: journalButton(context),
                onPressed: connection.checkAgain,
                child: const Text('Try again'),
              ),
            ],
          ],
        );
      },
    ),
  );
}
