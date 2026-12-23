import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'connection/services.dart';
import 'connection/session.dart';
import 'entry_page.dart';
import 'failure.dart';
import 'journal_components.dart';

class SignIn extends StatefulWidget {
  const SignIn({super.key, this.auth});

  /// Overrides the connected project's accounts in tests.
  final FirebaseAuth? auth;

  @override
  State<SignIn> createState() => _SignInState();
}

class _SignInState extends State<SignIn> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool creating = false;
  bool submitting = false;
  String? error;

  /// The Firebase code behind [error], which decides where it shows.
  String? code;

  /// Says what to change or do next. Firebase writes its own messages for
  /// developers, so they stay out of the screen.
  String explain(String code) => switch (code) {
    'invalid-email' => 'Enter a valid email address.',
    'email-already-in-use' =>
      'An account already has this email. Use the existing account instead.',
    'user-not-found' =>
      'No account in this project has this email. Check it, or create an '
          'account.',
    'user-disabled' =>
      'This account is disabled. Enable it in the Firebase console, then try '
          'again.',
    'missing-password' => 'Enter your password.',
    'weak-password' => 'Use a password with at least 6 characters.',
    'wrong-password' => 'The password is not correct. Try again.',
    'invalid-credential' || 'invalid-login-credentials' =>
      'The email or password is not correct. Check both, then try again.',
    'too-many-requests' =>
      'Too many attempts. Wait a few minutes, then try again.',
    'operation-not-allowed' =>
      'Email sign-in is off in this project. Turn it on in the Firebase '
          'console, then try again.',
    _ => failureText(
      creating ? 'Could not create the account' : 'Could not sign in',
      FirebaseException(plugin: 'firebase_auth', code: code),
    ),
  };

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (submitting) return;
    final address = email.text.trim();
    // Firebase reports an empty field as a lost connection to its plugin.
    final missing = address.isEmpty
        ? 'invalid-email'
        : password.text.isEmpty
        ? 'missing-password'
        : null;
    setState(() {
      submitting = missing == null;
      error = missing == null ? null : explain(missing);
      code = missing;
    });
    if (missing != null) return;
    try {
      final auth = widget.auth ?? services.auth;
      if (creating) {
        await auth.createUserWithEmailAndPassword(
          email: address,
          password: password.text,
        );
      } else {
        await auth.signInWithEmailAndPassword(
          email: address,
          password: password.text,
        );
      }
    } catch (e) {
      final code = e is FirebaseException ? e.code : 'unknown';
      if (mounted) {
        setState(() {
          error = explain(code);
          this.code = code;
        });
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final aboutEmail = const {
      'invalid-email',
      'email-already-in-use',
      'user-not-found',
      'user-disabled',
    }.contains(code);
    final aboutPassword = const {
      'missing-password',
      'weak-password',
      'wrong-password',
    }.contains(code);
    return EntryPage(
      children: [
        JournalHeading(creating ? 'Start your journal' : 'Open your journal'),
        const SizedBox(height: 8),
        JournalField(
          'Email',
          controller: email,
          keyboardType: TextInputType.emailAddress,
          error: aboutEmail ? error : null,
        ),
        const SizedBox(height: 16),
        JournalField(
          'Password',
          controller: password,
          secret: true,
          onSubmitted: (_) => submit(),
          error: aboutPassword ? error : null,
        ),
        if (error != null && !aboutEmail && !aboutPassword) ...[
          const SizedBox(height: 16),
          JournalNotice(JournalStatus.error, error!),
        ],
        const SizedBox(height: 16),
        FilledButton(
          style: journalButton(context),
          onPressed: submitting ? null : submit,
          child: Text(creating ? 'Create account' : 'Sign in'),
        ),
        if (submitting) ...[
          const SizedBox(height: 12),
          JournalProgress(creating ? 'Creating account' : 'Signing in'),
        ],
        const SizedBox(height: 4),
        TextButton(
          style: journalButton(context),
          onPressed: submitting
              ? null
              : () => setState(() {
                  creating = !creating;
                  error = null;
                }),
          child: Text(
            creating ? 'Use existing account' : 'Create an account',
            textAlign: TextAlign.center,
          ),
        ),
        if (ConnectionScope.maybeOf(context) case final session?) ...[
          const JournalHeading('Firebase project'),
          JournalFact(
            session.projectId,
            'Your Pawisdom account belongs to this project.',
          ),
          if (session.message case final message?) ...[
            JournalNotice(JournalStatus.warning, message),
            const SizedBox(height: 8),
          ],
          TextButton(
            style: journalButton(context),
            onPressed: submitting
                ? null
                : () => confirmDisconnect(context, session),
            child: const Text('Use a different project'),
          ),
        ],
      ],
    );
  }
}
