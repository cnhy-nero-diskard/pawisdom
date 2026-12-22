import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'connection/services.dart';
import 'connection/session.dart';
import 'entry_page.dart';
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

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (submitting) return;
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      final auth = widget.auth ?? services.auth;
      final address = email.text.trim();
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
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(() {
          error = e.message ?? e.code;
          code = e.code;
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
          const LinearProgressIndicator(),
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
          child: Text(creating ? 'Use existing account' : 'Create an account'),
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
