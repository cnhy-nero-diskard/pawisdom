import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/gym.dart';
import 'package:pawisdom/routine.dart';

import 'records_harness.dart';

void main() {
  for (final (label, path, routines) in [
    ('Routines', 'settings/gym', true),
    ('Personal shorthand', 'settings/rules', false),
  ]) {
    testWidgets('$label shows busy and opens once after a held read', (
      t,
    ) async {
      final release = Completer<void>();
      final store = MemoryStore()
        ..beforeGet = (read) => read == path ? release.future : Future.value();
      await openJournal(t, store);
      await t.tap(find.byKey(const ValueKey('Profile')));
      await t.pumpAndSettle();

      await t.tap(find.text(label));
      await t.pump();
      final busy = find.text('$label · Loading…');
      expect(busy, findsOneWidget);
      final button = find.ancestor(of: busy, matching: find.byType(TextButton));
      expect(t.widget<TextButton>(button).onPressed, isNull);
      await t.tap(busy);
      await t.pump();

      release.complete();
      await t.pumpAndSettle();
      expect(
        routines ? find.byType(RoutineEditor) : find.text('Save rules'),
        findsOneWidget,
      );
      expect(find.text('$label · Loading…', skipOffstage: false), findsNothing);
    });

    testWidgets('$label does not open after Profile is left during a read', (
      t,
    ) async {
      final release = Completer<void>();
      final store = MemoryStore()
        ..beforeGet = (read) => read == path ? release.future : Future.value();
      await openJournal(t, store);
      await t.tap(find.byKey(const ValueKey('Profile')));
      await t.pumpAndSettle();
      await t.tap(find.text(label));
      await t.pump();

      await t.tap(find.byKey(const ValueKey('Today')));
      await t.pumpAndSettle();
      release.complete();
      await t.pumpAndSettle();

      expect(find.byType(RoutineEditor), findsNothing);
      expect(find.text('Save rules'), findsNothing);
    });

    testWidgets('$label does not open over another Profile destination', (
      t,
    ) async {
      final release = Completer<void>();
      final store = MemoryStore()
        ..beforeGet = (read) => read == path ? release.future : Future.value();
      await openJournal(t, store);
      await t.tap(find.byKey(const ValueKey('Profile')));
      await t.pumpAndSettle();
      await t.tap(find.text(label));
      await t.pump();
      await t.tap(find.text('Gym equipment'));
      await t.pumpAndSettle();
      expect(find.byType(GymProfile), findsOneWidget);

      release.complete();
      await t.pumpAndSettle();
      expect(find.byType(GymProfile), findsOneWidget);
      expect(find.byType(RoutineEditor), findsNothing);
      expect(find.text('Save rules'), findsNothing);
    });
  }
}
