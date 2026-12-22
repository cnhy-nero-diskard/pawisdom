import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/ai_settings.dart';
import 'package:pawisdom/interpretation.dart' show Json;
import 'package:pawisdom/jev.dart';

import 'journal_harness.dart';
import 'records_harness.dart';

/// A journal whose reads fail, or never arrive.
class _Unread extends MemoryStore {
  _Unread(this.read);
  final Stream<Never> read;
  @override
  Stream<T> watch<T>(T Function() read) => this.read;
}

void main() {
  test('the key source reads only the signed-in account', () async {
    final keys = {'owner': 'tsk-owner-key', 'other': 'tsk-other-key'};
    final read = <String>[];
    String? uid = 'owner';
    final source = accountKeySource(
      currentUid: () => uid,
      read: (u) async {
        read.add(u);
        return keys[u];
      },
    );
    expect(await source(), 'tsk-owner-key');
    uid = 'other';
    expect(await source(), 'tsk-other-key');
    uid = 'third';
    expect(await source(), isNull);
    uid = null;
    expect(await source(), isNull);
    expect(read, ['owner', 'other', 'third']);
  });

  test('masks all but the last four characters', () {
    expect(maskKey('tsk-1234567890abcd'), '••••abcd');
    expect(maskKey('  tsk-xyz9  '), '••••xyz9');
    expect(maskKey('abcd'), '••••');
    expect(maskKey('ab'), '••••');
    expect(maskKey('tsk-1234567890abcd'), isNot(contains('tsk')));
  });

  group('screen', () {
    setUpAll(loadJournalFonts);
    late MemoryStore store;
    late KeyCheck answer;
    late List<String> checked;
    setUp(() {
      store = MemoryStore();
      answer = KeyCheck.accepted;
      checked = [];
    });

    Json? saved() => store.docs['settings/ai'];

    Future<void> open(
      WidgetTester t, {
      bool narrow = false,
      double width = 400,
      double height = 880,
    }) => showScreen(
      t,
      AiSettings(
        store: store,
        checkKey: (key) async {
          checked.add(key);
          return answer;
        },
      ),
      narrow: narrow,
      width: width,
      height: height,
    );

    Future<void> press(WidgetTester t, String label) async {
      await t.ensureVisible(find.text(label));
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    Finder detail(String text) => find.text(text, findRichText: true);

    testWidgets('names both providers, and hides what is typed', (t) async {
      await open(t);
      expect(find.textContaining('TypeSafe AI, or to Gemini'), findsOne);
      expect(detail('No key saved'), findsOne);
      expect(find.text('Remove key'), findsNothing);
      expect(t.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
    });

    testWidgets('saves and replaces a key, showing only its end', (t) async {
      await open(t);
      await t.enterText(find.byType(TextField), 'dummy-key-abcd');
      await press(t, 'Save key');
      expect(checked, ['dummy-key-abcd']);
      expect(saved(), {jevKeyField: 'dummy-key-abcd'});
      expect(find.text('Success · Key saved.'), findsOne);
      expect(detail('••••abcd'), findsOne);
      expect(find.textContaining('dummy-key'), findsNothing);

      answer = KeyCheck.unchecked;
      await t.enterText(find.byType(TextField), 'dummy-key-9876');
      await press(t, 'Replace key');
      expect(find.textContaining('Warning · Key saved, but Jev'), findsOne);
      expect(detail('••••9876'), findsOne);
    });

    testWidgets('a rejected key is marked at its field and not saved', (
      t,
    ) async {
      answer = KeyCheck.rejected;
      await open(t);
      await t.enterText(find.byType(TextField), 'dummy-key-wxyz');
      await press(t, 'Save key');
      expect(
        find.descendant(
          of: find.byType(TextField),
          matching: find.text('Jev rejected this key. Nothing was saved.'),
        ),
        findsOne,
      );
      expect(store.writes, isEmpty);
    });

    testWidgets('removes the key only once confirmed', (t) async {
      store.docs['settings/ai'] = {jevKeyField: 'dummy-key-abcd'};
      await open(t);
      await press(t, 'Remove key');
      await press(t, 'Cancel');
      expect(store.writes, isEmpty);
      await press(t, 'Remove key');
      await press(t, 'Remove');
      expect(saved(), isEmpty);
      expect(detail('No key saved'), findsOne);
      expect(find.textContaining('Success · Key removed.'), findsOne);
    });

    testWidgets('a failed write says the key was not updated', (t) async {
      store.interrupt = (_) =>
          FirebaseException(plugin: 'cloud_firestore', code: 'aborted');
      await open(t);
      await t.enterText(find.byType(TextField), 'dummy-key-abcd');
      await press(t, 'Save key');
      expect(find.text('Error · Could not update the key.'), findsOne);
    });

    testWidgets('does not claim there is no key before it has read one', (
      t,
    ) async {
      store = _Unread(StreamController<Never>().stream);
      await open(t);
      expect(detail('No key saved'), findsNothing);
      expect(find.textContaining('Your saved key'), findsOne);

      store = _Unread(Stream.error('private detail'));
      await t.pumpWidget(const SizedBox());
      await open(t);
      expect(detail('No key saved'), findsNothing);
      expect(find.textContaining('Error · Your saved key could not'), findsOne);
      expect(find.textContaining('private detail'), findsNothing);
    });

    testWidgets('fits a narrow screen with large text', (t) async {
      store.docs['settings/ai'] = {jevKeyField: 'dummy-key-abcd'};
      await open(t, narrow: true);
      await t.drag(find.byType(ListView), const Offset(0, -2000));
      await t.pumpAndSettle();
      expect(find.byType(TextField).hitTestable(), findsOne);
      expect(t.takeException(), isNull);
    });

    testWidgets('keeps the Jev field and Save key reachable in landscape', (
      t,
    ) async {
      await open(t, width: 800, height: 360);
      final field = find.byType(TextField);
      await t.scrollUntilVisible(
        field,
        80,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(field);
      await t.showKeyboard(field);
      t.view.viewInsets = const FakeViewPadding(bottom: 200);
      await t.pumpAndSettle();

      expect(field.hitTestable(), findsOne);
      expect(t.getRect(field).bottom, lessThanOrEqualTo(160));

      final save = find.text('Save key');
      expect(
        find.descendant(of: find.byType(ListView), matching: save),
        findsOne,
      );
      expect(save.hitTestable(), findsNothing);
      await t.ensureVisible(save);
      await t.pumpAndSettle();
      expect(save.hitTestable(), findsOne);
      expect(t.takeException(), isNull);
    });
  });
}
