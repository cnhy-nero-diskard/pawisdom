import 'dart:convert';

import 'package:file_selector/file_selector.dart';

import 'package:material_ui/material_ui.dart';

import '../entry_page.dart';
import '../journal_components.dart';
import 'config.dart';
import 'discovery.dart';

/// Reads the text of a file the user chooses, or null when they cancel.
typedef PickFile = Future<String?> Function();

/// The configuration files Pawisdom reads are a few kilobytes.
const _maxFileBytes = 256 * 1024;

/// Lets the user choose a google-services.json file.
Future<String?> pickConfigurationFile() async {
  final file = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'google-services.json',
        extensions: ['json'],
        mimeTypes: ['application/json', 'application/octet-stream', 'text/*'],
      ),
    ],
  );
  if (file == null) return null;
  if (await file.length() > _maxFileBytes) {
    throw const ConfigProblem.malformed();
  }
  try {
    return utf8.decode(await file.readAsBytes());
  } on FormatException {
    throw const ConfigProblem.malformed();
  }
}

/// Starts a discovery attempt: Google access, then the project list.
typedef StartDiscovery =
    Future<(DiscoverySession, List<FirebaseProject>)> Function();

Future<(DiscoverySession, List<FirebaseProject>)> startPlatformDiscovery() =>
    DiscoverySession.start(const PlatformAuthorizer());

/// Connects an unconfigured installation to the user's Firebase project.
///
/// Setup never saves anything itself: it hands a confirmed configuration to
/// [onConfirmed], and cancelling leaves saved settings unchanged.
class Setup extends StatefulWidget {
  const Setup({
    super.key,
    required this.onConfirmed,
    this.pickFile = pickConfigurationFile,
    this.startDiscovery = startPlatformDiscovery,
    this.notice,
  });

  final Future<void> Function(ClientConfig config) onConfirmed;
  final PickFile pickFile;
  final StartDiscovery startDiscovery;

  /// Explains why setup is showing, for example after a disconnect.
  final String? notice;

  @override
  State<Setup> createState() => _SetupState();
}

/// Where a configuration comes from.
enum _Source { google, file }

class _SetupState extends State<Setup> {
  ClientConfig? candidate;
  String? displayName;
  DiscoverySession? session;
  List<FirebaseProject>? projects;
  bool busy = false;
  String? problem;

  /// The source last tried, so its progress and problem show beside it.
  _Source? source;

  /// Bumped on every new action, so a late result from an abandoned one is
  /// dropped and its session closed.
  int attempt = 0;

  @override
  void dispose() {
    attempt++;
    session?.close();
    super.dispose();
  }

  void _begin(_Source next) {
    attempt++;
    session?.close();
    session = null;
    projects = null;
    setState(() {
      busy = true;
      problem = null;
      source = next;
    });
  }

  Future<void> importFile() async {
    _begin(_Source.file);
    final current = attempt;
    try {
      final text = await widget.pickFile();
      if (!mounted || current != attempt || text == null) return;
      final config = parseGoogleServices(text);
      setState(() {
        candidate = config;
        displayName = null;
      });
    } on ConfigProblem catch (p) {
      if (mounted && current == attempt) setState(() => problem = p.message);
    } catch (_) {
      if (mounted && current == attempt) {
        setState(() => problem = 'Could not read this file.');
      }
    } finally {
      if (mounted && current == attempt) setState(() => busy = false);
    }
  }

  Future<void> discover() async {
    _begin(_Source.google);
    final current = attempt;
    try {
      final (opened, found) = await widget.startDiscovery();
      if (!mounted || current != attempt) {
        await opened.close();
        return;
      }
      setState(() {
        session = opened;
        projects = found;
      });
    } catch (e) {
      _failDiscovery(current, e);
    } finally {
      if (mounted && current == attempt) setState(() => busy = false);
    }
  }

  Future<void> select(FirebaseProject project) async {
    final open = session;
    if (open == null) return;
    attempt++;
    final current = attempt;
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      final found = await open.select(project);
      if (!mounted || current != attempt) return;
      setState(() {
        candidate = found.config;
        displayName = found.displayName;
      });
    } catch (e) {
      _failDiscovery(current, e);
    } finally {
      if (mounted && current == attempt) {
        setState(() {
          busy = false;
          session = null;
          projects = null;
        });
      }
    }
  }

  void _failDiscovery(int current, Object error) {
    if (!mounted || current != attempt) return;
    setState(() {
      problem = switch (error) {
        DiscoveryProblem(:final message) => message,
        ConfigProblem(:final message) => message,
        _ => const DiscoveryProblem.unavailable().message,
      };
    });
  }

  void cancel() {
    attempt++;
    session?.close();
    setState(() {
      session = null;
      projects = null;
      candidate = null;
      displayName = null;
      busy = false;
      problem = null;
    });
  }

  Future<void> confirm(ClientConfig config) async {
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      await widget.onConfirmed(config);
    } catch (_) {
      if (mounted) {
        setState(() => problem = 'Could not save this project. Try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// The progress or problem of the source last tried.
  List<Widget> outcome(_Source of) => [
    if (source == of && busy) ...[
      const SizedBox(height: 12),
      JournalProgress(
        of == _Source.google ? 'Finding your projects' : 'Reading the file',
      ),
    ],
    if (source == of && problem != null) ...[
      const SizedBox(height: 12),
      JournalNotice(JournalStatus.error, problem!),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    if (candidate case final config?) {
      return Confirmation(
        config: config,
        displayName: displayName,
        busy: busy,
        problem: problem,
        onCancel: cancel,
        onConfirm: () => confirm(config),
      );
    }
    if (projects case final choices?) {
      return EntryPage(
        title: 'Connect Firebase',
        children: [
          const JournalHeading('Choose your Pawisdom project'),
          for (final project in choices)
            JournalEntry(
              project.displayName,
              detail: project.projectId,
              onPressed: busy ? null : () => select(project),
            ),
          if (busy) const JournalProgress('Opening the project'),
          const SizedBox(height: 8),
          TextButton(
            style: journalButton(context),
            onPressed: cancel,
            child: const Text('Cancel'),
          ),
        ],
      );
    }
    final small = Theme.of(context).textTheme.bodyMedium!
        .copyWith(fontSize: 14);
    return EntryPage(
      title: 'Connect Firebase',
      children: [
        if (widget.notice case final notice?) ...[
          const SizedBox(height: 16),
          JournalNotice(JournalStatus.warning, notice),
        ],
        const SizedBox(height: 24),
        const Center(child: JournalMark(Icons.menu_book_outlined)),
        const Center(child: JournalHeading('Your journal, your project')),
        Text(
          'Pawisdom keeps your journal in a Firebase project you own. '
          'Connect the project whose Android app is $appPackage. Only the '
          'project ID, project number, app ID and API key are kept, on '
          'this device.',
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          style: journalButton(context),
          onPressed: busy ? null : discover,
          icon: const Icon(Icons.travel_explore),
          label: Text(
            source == _Source.google && problem != null
                ? 'Try Google again'
                : 'Find my projects with Google',
          ),
        ),
        ...outcome(_Source.google),
        const SizedBox(height: 12),
        Text(
          'Google asks you to allow read-only access to every Firebase '
          'project your account can open. Pawisdom reads only the project '
          'you choose and keeps no Google token. Google may remember that '
          'you allowed access: to revoke it, remove Pawisdom under '
          'Third-party apps & services at myaccount.google.com/permissions.',
          style: small,
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          style: journalOutline(context),
          onPressed: busy ? null : importFile,
          icon: const Icon(Icons.file_open_outlined),
          label: const Text('Choose google-services.json'),
        ),
        ...outcome(_Source.file),
        const SizedBox(height: 12),
        Text('You’ll review the project before connecting.', style: small),
      ],
    );
  }
}

/// Shows which project a configuration belongs to before it is saved.
class Confirmation extends StatelessWidget {
  const Confirmation({
    super.key,
    required this.config,
    required this.busy,
    required this.onCancel,
    required this.onConfirm,
    this.displayName,
    this.problem,
  });

  final ClientConfig config;
  final bool busy;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;
  final String? displayName;

  /// Why the last attempt to connect stopped.
  final String? problem;

  @override
  Widget build(BuildContext context) => EntryPage(
    title: 'Connect Firebase',
    footer: JournalFooter(
      'Connect',
      busy: busy,
      onPressed: onConfirm,
      notice: problem == null
          ? null
          : JournalNotice(JournalStatus.error, problem!),
      secondary: 'Cancel',
      onSecondary: onCancel,
    ),
    children: [
      const JournalHeading('Connect to this project?'),
      if (displayName != null) JournalFact('Project', displayName!),
      ...projectIdentity(config),
      const SizedBox(height: 8),
      const Text(
        'Then sign in with your Pawisdom email and password for this '
        'project. Changing projects later restarts the app.',
      ),
    ],
  );
}

/// What identifies a project. The API key stays out of sight.
List<Widget> projectIdentity(ClientConfig config) => [
  JournalFact('Project ID', config.projectId),
  JournalFact('Project number', config.projectNumber),
  JournalFact('Android app', config.appId),
];
