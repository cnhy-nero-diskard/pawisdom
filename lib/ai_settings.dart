import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'connection/services.dart';
import 'jev.dart';
import 'journal_components.dart';
import 'journal_store.dart';

/// The field in `users/{uid}/settings/ai` that holds the account's Jev key.
const jevKeyField = 'typesafeApiKey';

DocumentReference<Map<String, dynamic>> aiSettings(String uid) => services
    .firestore
    .collection('users')
    .doc(uid)
    .collection('settings')
    .doc('ai');

DocumentReference<Map<String, dynamic>> _settings(JournalStore store) =>
    store.owner.collection('settings').doc('ai');

/// Reads [uid]'s Jev key from the cache first and the server on a miss.
Future<String?> readJevKey(String uid) async {
  final ref = aiSettings(uid);
  DocumentSnapshot<Map<String, dynamic>> snapshot;
  try {
    snapshot = await ref.get(const GetOptions(source: Source.cache));
  } on FirebaseException {
    snapshot = await ref.get();
  }
  final key = snapshot.data()?[jevKeyField];
  return key is String && key.trim().isNotEmpty ? key.trim() : null;
}

Future<void> saveJevKey(JournalStore store, String key) => store.writer.set(
  _settings(store),
  {jevKeyField: key.trim()},
  SetOptions(merge: true),
);

Future<void> removeJevKey(JournalStore store) => store.writer.set(
  _settings(store),
  {jevKeyField: FieldValue.delete()},
  SetOptions(merge: true),
);

/// A key source that only ever reads the signed-in account's own key.
KeySource accountKeySource({
  String? Function()? currentUid,
  Future<String?> Function(String uid)? read,
}) {
  final uid = currentUid ?? () => services.auth.currentUser?.uid;
  final reader = read ?? readJevKey;
  return () async {
    final current = uid();
    return current == null ? null : reader(current);
  };
}

/// Shows only the last four characters of a key.
String maskKey(String key) {
  final k = key.trim();
  return k.length <= 4 ? '••••' : '••••${k.substring(k.length - 4)}';
}

/// Lets the signed-in account add, replace and remove its Jev key.
class AiSettings extends StatefulWidget {
  const AiSettings({super.key, required this.store, this.checkKey});
  final JournalStore store;

  /// Checks a key with Jev before it is saved. Injectable for tests.
  final Future<KeyCheck> Function(String key)? checkKey;

  @override
  State<AiSettings> createState() => _AiSettingsState();
}

class _AiSettingsState extends State<AiSettings> {
  final field = TextEditingController();
  late final settings = _settings(widget.store).snapshots();
  bool busy = false;

  /// Whether Jev refused the key in the field.
  bool rejected = false;
  (JournalStatus, String)? result;

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void _write(
    Future<void> write,
    String done, [
    JournalStatus status = JournalStatus.success,
  ]) {
    // An offline write completes only when it reaches the server, so the
    // screen follows the local snapshot instead of waiting for it.
    write.catchError((Object _) {
      if (mounted) {
        setState(
          () => result = (JournalStatus.error, 'Could not update the key.'),
        );
      }
    });
    field.clear();
    setState(() => result = (status, done));
  }

  Future<void> save() async {
    final key = field.text.trim();
    if (key.isEmpty || busy) return;
    setState(() {
      busy = true;
      rejected = false;
      result = null;
    });
    final check = widget.checkKey ?? JevDecider(() async => null).checkKey;
    final answer = await check(key);
    if (!mounted) return;
    setState(() => busy = false);
    switch (answer) {
      case KeyCheck.rejected:
        setState(() => rejected = true);
      case KeyCheck.accepted:
        _write(saveJevKey(widget.store, key), 'Key saved.');
      case KeyCheck.unchecked:
        _write(
          saveJevKey(widget.store, key),
          'Key saved, but Jev could not be reached to check it.',
          JournalStatus.warning,
        );
    }
  }

  Future<void> remove() async {
    final confirmed = await showJournalConfirmation(
      context,
      title: 'Remove this key?',
      message:
          'Gemini then answers every request. To use Jev again, you need to '
          'enter the key again.',
      action: 'Remove',
    );
    if (confirmed != true || !mounted) return;
    setState(() => rejected = false);
    _write(
      removeJevKey(widget.store),
      'Key removed. Gemini answers from now on.',
    );
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: settings,
        builder: (context, snapshot) {
          final saved = snapshot.data?.data()?[jevKeyField];
          final hasKey = saved is String && saved.trim().isNotEmpty;
          final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
          final footer = JournalFooter(
            hasKey ? 'Replace key' : 'Save key',
            busy: busy,
            onPressed: save,
            inScroll: keyboardOpen,
            notice: switch (result) {
              (final status, final text) => JournalNotice(status, text),
              null => null,
            },
          );
          return Scaffold(
            appBar: AppBar(title: const Text('AI settings')),
            bottomNavigationBar: keyboardOpen ? null : footer,
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                const JournalHeading('What is sent'),
                const Text(
                  'Lines with comments, and substitute requests, are sent to '
                  'Jev by TypeSafe AI, or to Gemini when Jev is unavailable. '
                  'Without a key, Gemini answers every request. Your key is '
                  'stored with your account and sent only to Jev.',
                ),
                const JournalHeading('Jev API key'),
                if (snapshot.hasError)
                  const JournalNotice(
                    JournalStatus.error,
                    'Your saved key could not be read. Check your connection, then open this screen again.',
                  )
                else if (!snapshot.hasData)
                  const JournalNotice(JournalStatus.loading, 'Your saved key')
                else
                  JournalFact(
                    'Saved key',
                    hasKey ? maskKey(saved) : 'No key saved',
                    trailing: hasKey
                        ? TextButton(
                            style: journalButton(context),
                            onPressed: busy ? null : remove,
                            child: const Text('Remove key'),
                          )
                        : null,
                  ),
                const SizedBox(height: 16),
                JournalField(
                  hasKey ? 'New Jev API key' : 'Jev API key',
                  controller: field,
                  secret: true,
                  onSubmitted: (_) => save(),
                  error: rejected
                      ? 'Jev rejected this key. Nothing was saved.'
                      : null,
                ),
                if (keyboardOpen) footer,
              ],
            ),
          );
        },
      );
}
