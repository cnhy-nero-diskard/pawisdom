import 'package:firebase_core/firebase_core.dart' show FirebaseException;

import 'connection/generation.dart';

/// Says what failed and what to do next, such as `Could not save this
/// station. Check your connection, then try again.`
///
/// [error] only picks the advice. Its own text can hold document paths, keys
/// or tokens, so it never reaches the screen.
String failureText(String action, Object error, {String retry = 'try again'}) {
  final advice = switch (error) {
    GenerationClosed() => 'Pawisdom is disconnecting from this project.',
    FirebaseException(
      code: 'unavailable' || 'deadline-exceeded' || 'network-request-failed',
    ) =>
      'Check your connection, then $retry.',
    FirebaseException(code: 'permission-denied' || 'unauthenticated') =>
      'Check that this account can open the Firebase project, then $retry.',
    FirebaseException(code: 'resource-exhausted') =>
      'The Firebase project has reached its quota. Wait a while, then $retry.',
    _ => '${retry[0].toUpperCase()}${retry.substring(1)}.',
  };
  return '$action. $advice';
}
