import 'dart:async';

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:material_ui/material_ui.dart';

class FinishConfirmation extends StatefulWidget {
  const FinishConfirmation({
    super.key,
    this.duration = const Duration(seconds: 5),
  });

  final Duration duration;

  /// How long the question waits. A screen reader takes most of the usual five
  /// seconds to read it out, before the user has moved to an action.
  static Duration window(BuildContext context) =>
      Duration(seconds: MediaQuery.accessibleNavigationOf(context) ? 30 : 5);

  @override
  State<FinishConfirmation> createState() => _FinishConfirmationState();
}

class _FinishConfirmationState extends State<FinishConfirmation>
    with WidgetsBindingObserver {
  late final Timer timer;
  late final Timer confirmationDelay;
  late int remaining = widget.duration.inSeconds;
  bool canConfirm = false;
  bool closed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    confirmationDelay = Timer(kDoubleTapTimeout, () {
      if (mounted) setState(() => canConfirm = true);
    });
    timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final seconds = widget.duration.inSeconds - timer.tick;
      if (seconds <= 0) {
        close(false);
      } else {
        setState(() => remaining = seconds);
      }
    });
  }

  void close(bool confirmed) {
    // Back or a barrier tap may already have started the exit animation.
    if (closed ||
        (confirmed && !canConfirm) ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    closed = true;
    timer.cancel();
    confirmationDelay.cancel();
    Navigator.of(context).pop(confirmed);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      close(false);
    }
  }

  @override
  void dispose() {
    timer.cancel();
    confirmationDelay.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(
      'Finish this workout?',
      style: Theme.of(context).textTheme.titleLarge,
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Continuing workout in $remaining s',
          semanticsLabel:
              'Continuing workout in $remaining '
              '${remaining == 1 ? 'second' : 'seconds'}',
          style: Theme.of(context).textTheme.bodyLarge!
              .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
        const SizedBox(height: 12),
        ExcludeSemantics(
          child: LinearProgressIndicator(
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
            value: remaining / widget.duration.inSeconds,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: canConfirm ? () => close(true) : null,
        child: const Text('Finish workout'),
      ),
      FilledButton(
        autofocus: true,
        onPressed: () => close(false),
        child: const Text('Continue workout'),
      ),
    ],
  );
}
