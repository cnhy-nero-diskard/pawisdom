import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../journal_components.dart';
import '../journal_motion.dart';
import '../journal_theme.dart';
import 'checks.dart';
import 'download.dart';
import 'installer.dart';
import 'release.dart';

class UpdateHost extends StatefulWidget {
  const UpdateHost({
    super.key,
    required this.checks,
    required this.child,
    this.createDownload = Download.new,
  });
  final Checks checks;
  final Download Function(Release) createDownload;
  final Widget child;

  static UpdateState? of(BuildContext context) =>
      context.findAncestorStateOfType<UpdateState>();
  @override
  UpdateState createState() => UpdateState();
}

class UpdateState extends State<UpdateHost> with WidgetsBindingObserver {
  final changes = ValueNotifier<int>(0);
  bool Function()? workout;
  Download? transfer;
  Release? downloaded;
  int received = 0;
  int? total;
  bool promptInstall = false;
  bool installing = false;
  bool checking = false;
  Release? offer;
  String? message;

  /// Why the last install stopped, kept on the App updates page.
  String? stopped;
  bool retry = false;
  bool manual = false;
  bool showing = false;
  int checkVersion = 0;

  bool get available => widget.checks.enabled;
  bool get safe =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
      !(workout?.call() ?? false) &&
      FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<EditableText>() ==
          null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && available) {
        unawaited(startup());
      }
    });
  }

  Future<void> startup() async {
    try {
      if (await updatesChannel.invokeMethod<bool>('startup') == true &&
          mounted) {
        showJournalFeedback(context, 'Pawisdom was updated.');
      }
    } catch (_) {
      // A cleanup error must not block discovery.
    }
    if (mounted) await check();
  }

  void refresh() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) changes.value++;
      });
    } else {
      changes.value++;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => refresh();

  @override
  void dispose() {
    FocusManager.instance.removeListener(refresh);
    WidgetsBinding.instance.removeObserver(this);
    transfer?.cancel();
    changes.dispose();
    super.dispose();
  }

  Future<void> check({bool requested = false}) async {
    if (transfer != null || installing) return;
    if (checking) {
      if (requested) {
        manual = true;
        unawaited(
          widget.checks
              .check(manual: true)
              .then<void>((_) {}, onError: (Object _) {}),
        );
      }
      return;
    }
    checkVersion++;
    offer = null;
    promptInstall = false;
    checking = true;
    manual = requested;
    retry = false;
    message = null;
    stopped = null;
    refresh();
    try {
      offer = await widget.checks.check(manual: requested);
      if (manual && offer == null) {
        message = 'No newer stable version is available.';
      }
    } catch (error) {
      if (manual) {
        retry = true;
        message = error is RateLimited
            ? 'GitHub has limited requests. Try again later.'
            : 'Could not check GitHub for updates. Check your connection and retry.';
      }
    } finally {
      manual = false;
      checking = false;
      refresh();
    }
  }

  Future<void> resumeInstall() async {
    final release = downloaded;
    if (release == null || checking || transfer != null || installing) return;
    installing = true;
    stopped = null;
    refresh();
    String? notice;
    try {
      final outcome = await install(
        release,
        safe: () => mounted && safe && ModalRoute.isCurrentOf(context) == true,
        explain: () async =>
            await showJournalConfirmation(
              context,
              title: 'Allow Pawisdom to install updates?',
              message: 'In Android settings, allow installs from this source. Android will still ask you to confirm the update.',
              action: 'Open settings',
            ) ==
            true,
      );
      switch (outcome) {
        case InstallOutcome.invalid:
          downloaded = null;
          notice = 'Update verification failed. Check for updates to retry.';
        case InstallOutcome.deferred:
          notice = 'Resume the update from Settings after logging.';
        case InstallOutcome.denied:
          notice = 'Install permission was not granted. Retry from Settings.';
        case InstallOutcome.returned:
          break;
      }
    } catch (_) {
      notice = 'Could not open the installer. Retry from Settings.';
    } finally {
      installing = false;
      stopped = notice;
      refresh();
    }
    if (mounted && notice != null) showJournalFeedback(context, notice);
  }

  Future<void> download(Release release) async {
    if (checking || transfer != null || installing) return;
    final job = widget.createDownload(release);
    downloaded = null;
    transfer = job;
    received = 0;
    total = null;
    refresh();
    try {
      await job.fetch((bytes, size) {
        received = bytes;
        total = size;
        refresh();
      });
      if (job.cancelled || !await verify(release) || job.cancelled) {
        throw const FormatException();
      }
      if (!mounted || !identical(transfer, job)) return;
      downloaded = release;
      promptInstall = true;
      message = 'Pawisdom ${release.version} downloaded and verified.';
    } catch (_) {
      if (identical(transfer, job)) {
        await updatesChannel.invokeMethod<void>('cleanup').catchError((_) {});
        if (mounted && !job.cancelled) {
          message = 'Download failed or the update could not be verified. Check for updates to try again.';
          retry = true;
        }
      }
    } finally {
      if (identical(transfer, job)) transfer = null;
      refresh();
    }
  }

  void presentWhenCurrent(BuildContext origin) {
    if (ModalRoute.isCurrentOf(origin) != true) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && origin.mounted) present(origin);
    });
  }

  Future<void> present(BuildContext origin) async {
    if (showing ||
        checking ||
        transfer != null ||
        installing ||
        !safe ||
        !origin.mounted ||
        ModalRoute.isCurrentOf(context) != true ||
        ModalRoute.of(origin)?.isCurrent != true) {
      return;
    }
    final version = checkVersion;
    final release = offer;
    final info = message;
    final ready = promptInstall;
    if (release == null && info == null) return;
    promptInstall = false;
    showing = true;
    offer = null;
    message = null;
    final action = await showJournalChoice<String>(
      origin,
      title: release == null ? 'App updates' : release.title,
      message: release?.notes ?? info!,
      choices: [
        if (release != null) ('Skip this version', 'skip'),
        (release == null ? 'Close' : 'Later', null),
        if (release != null) ('Download', 'download'),
        if (ready) ('Install', 'install'),
        if (retry) ('Retry', 'retry'),
      ],
    );
    if (!mounted) return;
    showing = false;
    if (version != checkVersion) {
      refresh();
      return;
    }
    if (action == 'install') await resumeInstall();
    if (action == 'download') await download(release!);
    if (action == 'retry') await check(requested: true);
    if (action == 'skip') {
      try {
        await widget.checks.skip(release!);
      } catch (_) {
        message =
            'Could not skip this version. Check for updates to choose again.';
      }
    }
    refresh();
  }

  Future<void> viewDeferredDetails(BuildContext origin) async {
    final release = offer;
    final info = message;
    if (showing ||
        checking ||
        transfer != null ||
        installing ||
        !origin.mounted ||
        (release == null && info == null)) {
      return;
    }
    showing = true;
    await showJournalChoice<void>(
      origin,
      title: release == null ? 'App updates' : release.title,
      message:
          '${release?.notes ?? info!}\n\n'
          'This is a read-only view. Pawisdom keeps downloads and installation '
          'paused until the workout state is known to be safe. If sign-out was '
          'refused, stay signed in to preserve pending changes. Finish logging, '
          'or restore Firebase project access if the draft cannot load. Once '
          'the draft and changes have synced, retry sign-out to use the full '
          'update actions from the sign-in screen.',
      choices: [('Close', null)],
    );
    if (!mounted) return;
    showing = false;
    refresh();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

extension on Release {
  String get title => 'Pawisdom $version (+$code)';
}

class UpdateSettings extends StatelessWidget {
  const UpdateSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final host = UpdateHost.of(context);
    if (host == null || !host.available) return const SizedBox.shrink();
    return ValueListenableBuilder<int>(
      valueListenable: host.changes,
      builder: (context, _, _) {
        host.presentWhenCurrent(context);
        if (host.transfer case final job?) {
          final percent = host.total == null
              ? null
              : host.received / host.total!;
          return IconButton(
            tooltip: 'Cancel download (${host.received ~/ 1024} KB)',
            icon: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: percent,
                  strokeWidth: 2,
                  color: JournalRoles.of(context).onHeader,
                ),
                const Icon(Icons.close, size: 18),
              ],
            ),
            onPressed: job.cancel,
          );
        }
        if (host.checking || host.installing) {
          return SizedBox.square(
            dimension: 48,
            child: Center(
              child: SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(
                  color: JournalRoles.of(context).onHeader,
                  semanticsLabel: host.checking
                      ? 'Checking for updates'
                      : 'Installing update',
                ),
              ),
            ),
          );
        }
        return PopupMenuButton<String>(
          tooltip: 'Settings',
          popUpAnimationStyle: journalAnimation(context),
          icon: const Icon(Icons.settings_outlined),
          itemBuilder: (_) => [
            if (host.downloaded != null)
              const PopupMenuItem(
                value: 'install',
                child: Text('Resume update'),
              ),
            if (!host.safe && (host.offer != null || host.message != null))
              const PopupMenuItem(
                value: 'details',
                child: Text('View update details'),
              ),
            const PopupMenuItem(
              value: 'check',
              child: Text('Check for updates'),
            ),
          ],
          onSelected: (action) {
            FocusManager.instance.primaryFocus?.unfocus();
            if (action == 'install') {
              host.resumeInstall();
              return;
            }
            if (action == 'details') {
              host.viewDeferredDetails(context);
              return;
            }
            host.check(requested: true);
            if (!host.safe) {
              showJournalFeedback(
                context,
                'Update results are waiting. Finish logging or choose View update details in Settings. If sign-out is refused, stay signed in while project changes sync.',
              );
            }
          },
        );
      },
    );
  }
}

/// Listens independently of the selected tab. The settings route also presents
/// manual results while it covers the shell.
class UpdatePresenter extends StatelessWidget {
  const UpdatePresenter({super.key});
  @override
  Widget build(BuildContext context) {
    final host = UpdateHost.of(context);
    if (host == null || !host.available) return const SizedBox.shrink();
    return ValueListenableBuilder<int>(
      valueListenable: host.changes,
      builder: (context, _, _) {
        host.presentWhenCurrent(context);
        return const SizedBox.shrink();
      },
    );
  }
}

class TransferIndicator extends StatelessWidget {
  const TransferIndicator({super.key});
  @override
  Widget build(BuildContext context) {
    final host = UpdateHost.of(context);
    if (host == null || !host.available) return const SizedBox.shrink();
    return ValueListenableBuilder<int>(
      valueListenable: host.changes,
      builder: (context, _, _) {
        final job = host.transfer;
        if (job == null && !host.installing) return const SizedBox.shrink();
        final total = host.total;
        final progress = total == null || total <= 0
            ? '${host.received ~/ 1024} KB'
            : '${(100 * host.received / total).floor()}%';
        final roles = JournalRoles.of(context);
        return ColoredBox(
          color: roles.accent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  // In large text the action moves below the progress.
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    runAlignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        job == null
                            ? 'Installing update…'
                            : 'Downloading · $progress',
                        style: TextStyle(color: roles.onAccent),
                      ),
                      if (job != null)
                        TextButton(
                          style: journalButton(context, onAccent: true)
                              .copyWith(
                                foregroundColor: WidgetStatePropertyAll(
                                  roles.onAccent,
                                ),
                              ),
                          onPressed: job.cancel,
                          child: const Text('Cancel'),
                        ),
                    ],
                  ),
                ),
              ),
              // The size is unknown until the server answers.
              job == null || total == null || total <= 0
                  ? const SizedBox(height: 4)
                  : LinearProgressIndicator(
                      color: roles.onAccent,
                      backgroundColor: roles.accent,
                      value: host.received / total,
                    ),
            ],
          ),
        );
      },
    );
  }
}

class AppUpdates extends StatelessWidget {
  const AppUpdates({super.key});
  @override
  Widget build(BuildContext context) {
    final host = UpdateHost.of(context);
    return Scaffold(
      appBar: AppBar(title: const JournalFit('App updates')),
      body: host == null || !host.available
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Update checks are unavailable in this build.'),
            )
          : ValueListenableBuilder<int>(
              valueListenable: host.changes,
              builder: (context, _, _) => Column(
                children: [
                  const UpdatePresenter(),
                  const TransferIndicator(),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (host.checking) ...[
                          const JournalNotice(
                            JournalStatus.loading,
                            'Checking GitHub for updates',
                          ),
                          const SizedBox(height: 12),
                          const ExcludeSemantics(
                            child: LinearProgressIndicator(),
                          ),
                        ],
                        if (host.stopped case final reason?) ...[
                          JournalNotice(JournalStatus.warning, reason),
                          const SizedBox(height: 16),
                        ],
                        if (host.transfer == null &&
                            !host.installing &&
                            !host.checking) ...[
                          JournalEntry(
                            'Check for updates',
                            onPressed: () => host.check(requested: true),
                          ),
                          if (!host.safe &&
                              (host.offer != null || host.message != null))
                            JournalEntry(
                              'View update details',
                              onPressed: () =>
                                  host.viewDeferredDetails(context),
                            ),
                          if (host.downloaded != null)
                            JournalEntry(
                              'Resume update',
                              onPressed: host.resumeInstall,
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
