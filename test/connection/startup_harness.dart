import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/account.dart';
import 'package:pawisdom/connection/config.dart';
import 'package:pawisdom/connection/record.dart';
import 'package:pawisdom/connection/session.dart';
import 'package:pawisdom/connection/startup.dart';
import 'package:pawisdom/journal_theme.dart';

/// The appearance the tests run in.
var appearance = Brightness.light;

/// A launch with fake storage, file picker and Firebase.
class Harness {
  Harness({this.saved = const NoRecord(), List<String?> files = const []})
    : files = [...files];

  SavedRecord saved;
  final List<String?> files;
  final writes = <ConnectionRecord>[];
  final connects = <ClientConfig>[];
  final cleanups = <ConnectionRecord>[];
  int restarts = 0;
  Object? connectError;
  Object? pendingError;
  int pendingWaits = 0;
  Object? saveError;
  Object? cleanupError;
  bool legacy = false;
  Object? legacyError;
  ClientConfig? compiled;
  Completer<void>? sync;
  Object? migrateError;
  final migrations = <ConnectionRecord>[];

  Widget get app => MaterialApp(theme: journalTheme(appearance), home: startup);

  Widget get startup => Startup(
    journal: (_) => const SignIn(),
    load: () async => saved,
    save: (record) async {
      if (saveError case final error?) throw error;
      writes.add(record);
      saved = Saved(record);
    },
    connect: (config) async {
      connects.add(config);
      if (connectError case final error?) throw error;
    },
    pickFile: () async => files.removeAt(0),
    session: (record) => ConnectionSession(
      record: record,
      save: (record) async {
        writes.add(record);
        saved = Saved(record);
      },
      waitForPendingWrites: () async {
        pendingWaits++;
        if (pendingError case final error?) throw error;
      },
      restart: () async => restarts++,
    ),
    cleanup: (record) async {
      cleanups.add(record);
      if (cleanupError case final error?) throw error;
      restarts++;
    },
    restart: () async => restarts++,
    compiled: compiled,
    legacy: () async {
      if (legacyError case final error?) throw error;
      return legacy;
    },
    migrate: (record) async {
      migrations.add(record);
      if (migrateError case final error?) throw error;
      await sync?.future;
      final connected = record.completeMigration();
      writes.add(connected);
      saved = Saved(connected);
      return connected;
    },
  );
}
