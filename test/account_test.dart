import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/account.dart';
import 'package:pawisdom/connection/record.dart';
import 'package:pawisdom/connection/session.dart';
import 'package:pawisdom/journal_components.dart';

import 'connection/fixtures.dart';
import 'journal_harness.dart';

/// Records each attempt, then waits for [answer] or fails with [failure].
class FakeAuth extends Fake implements FirebaseAuth {
  final attempts = <(String, String, String)>[];
  Completer<void>? answer;
  FirebaseAuthException? failure;

  Future<UserCredential> _attempt(String kind, String email, String pw) async {
    attempts.add((kind, email, pw));
    await answer?.future;
    if (failure case final failure?) throw failure;
    return _Credential();
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) => _attempt('sign in', email, password);

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) => _attempt('create', email, password);
}

class _Credential extends Fake implements UserCredential {}

void main() {
  late FakeAuth auth;
  setUp(() => auth = FakeAuth());

  final email = find.byType(TextField).first;
  final password = find.byType(TextField).last;

  for (final mode in Brightness.values) {
    group(mode.name, () {
      Future<void> open(WidgetTester t) =>
          showScreen(t, SignIn(auth: auth), brightness: mode);

      testWidgets('the keyboard submits a masked password once', (t) async {
        auth.answer = Completer();
        await open(t);
        expect(t.widget<TextField>(password).obscureText, isTrue);
        expect(t.widget<TextField>(password).enableSuggestions, isFalse);
        await t.enterText(email, ' paw@example.com ');
        await t.enterText(password, 'demo-password');
        await t.testTextInput.receiveAction(TextInputAction.done);
        await t.pump();
        expect(auth.attempts, [
          ('sign in', 'paw@example.com', 'demo-password'),
        ]);

        // Nothing else can start while the first attempt runs.
        expect(find.byType(LinearProgressIndicator), findsOne);
        for (final label in ['Sign in', 'Create an account']) {
          final button = find.ancestor(
            of: find.text(label),
            matching: find.bySubtype<ButtonStyleButton>(),
          );
          expect(t.widget<ButtonStyleButton>(button).enabled, isFalse);
        }
        await t.testTextInput.receiveAction(TextInputAction.done);
        expect(auth.attempts, hasLength(1));

        auth.answer!.complete();
        await t.pumpAndSettle();
        expect(find.byType(LinearProgressIndicator), findsNothing);
      });

      testWidgets('creates an account only after switching to it', (t) async {
        await open(t);
        await t.tap(find.text('Create an account'));
        await t.pumpAndSettle();
        await t.enterText(email, 'paw@example.com');
        await t.enterText(password, 'demo-password');
        await t.tap(find.text('Create account'));
        await t.pumpAndSettle();
        expect(auth.attempts.single.$1, 'create');
      });

      testWidgets('a failure shows beside what it concerns', (t) async {
        await open(t);
        await t.enterText(email, 'paw@example.com');
        await t.enterText(password, 'password');
        Future<void> fail(String code) async {
          // Firebase's own text is for developers, so the screen has its own.
          auth.failure = FirebaseAuthException(
            code: code,
            message: 'INTERNAL [ key=demo-secret ]',
          );
          await t.tap(find.text('Sign in'));
          await t.pumpAndSettle();
          expect(find.textContaining('demo-secret'), findsNothing);
        }

        String? error(Finder field) =>
            t.widget<TextField>(field).decoration!.errorText;

        await fail('invalid-email');
        expect(error(email), 'Enter a valid email address.');
        expect(error(password), isNull);
        await fail('wrong-password');
        expect(error(email), isNull);
        expect(error(password), 'The password is not correct. Try again.');
        await fail('network-request-failed');
        expect(error(email), isNull);
        expect(error(password), isNull);
        expect(
          find.text(
            'Error · Could not sign in. Check your connection, then try again.',
          ),
          findsOne,
        );

        await t.tap(find.text('Create an account'));
        await t.pumpAndSettle();
        expect(find.byType(JournalNotice), findsNothing);
      });

      testWidgets('an empty field asks for its value', (t) async {
        await open(t);
        auth.failure = FirebaseAuthException(code: 'channel-error');
        String? error(Finder field) =>
            t.widget<TextField>(field).decoration!.errorText;
        await t.enterText(email, ' ');
        await t.tap(find.text('Sign in'));
        await t.pumpAndSettle();
        expect(error(email), 'Enter a valid email address.');
        await t.enterText(email, 'paw@example.com');
        await t.enterText(password, '');
        await t.tap(find.text('Sign in'));
        await t.pumpAndSettle();
        expect(error(email), isNull);
        expect(error(password), 'Enter your password.');
      });
    });
  }

  testWidgets('a refused project switch explains itself on sign-in', (t) async {
    final session = ConnectionSession(
      record: ConnectionRecord.connect(null, fixtureConfig).markJournalOpened(),
      save: (_) async {},
      waitForPendingWrites: () async => throw TimeoutException('offline'),
      restart: () async => fail('A refused switch must not restart'),
    );
    addTearDown(session.dispose);
    await showScreen(
      t,
      ConnectionScope(
        session: session,
        child: SignIn(auth: auth),
      ),
    );
    await t.tap(find.text('Use a different project'));
    await t.pumpAndSettle();
    expect(find.text('Disconnect $fixtureProject?'), findsOne);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(session.stage, DisconnectStage.none);

    await t.tap(find.text('Use a different project'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Disconnect'));
    await t.pumpAndSettle();
    expect(session.stage, DisconnectStage.kept);
    expect(find.textContaining('kept the project and local data'), findsOne);
  });
}
