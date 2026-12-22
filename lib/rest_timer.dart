import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'journal_components.dart';

enum RestStatus { unknown, running, idle, unavailable }

bool restBlocksUpdates(RestStatus status) => status != RestStatus.idle;

/// Common rests, from short accessory work to heavy sets.
const restPresets = [40, 60, 90, 120, 180, 300];

String restClock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

class RestTimer extends StatefulWidget {
  const RestTimer({
    super.key,
    required this.owner,
    required this.session,
    required this.onStart,
    this.onStatus,
    this.builder,
    this.now = _now,
  });
  final String owner;
  final String session;
  final VoidCallback onStart;
  final ValueChanged<RestStatus>? onStatus;
  final int Function() now;
  // Keep the native subscription above both the dock and the training header.
  // [dismiss] is set while a finished rest waits to be dismissed.
  final Widget Function(
    Widget controls,
    String? countdown,
    VoidCallback? dismiss,
  )?
  builder;

  static int _now() => DateTime.now().millisecondsSinceEpoch;

  static const channel = MethodChannel('fitness_journal/rest');
  static Future<void> clear(String owner, String session) => channel
      .invokeMethod<dynamic>('clear', {'owner': owner, 'session': session})
      .then((_) {});

  @override
  State<RestTimer> createState() => _RestTimerState();
}

class _RestTimerState extends State<RestTimer> with WidgetsBindingObserver {
  Timer? ticker;
  int seconds = 90;
  int deadline = 0;
  bool alerts = true;
  bool exact = true;
  bool ready = false;
  String? problem;
  int request = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    call('read');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) call('read');
  }

  @override
  void dispose() {
    ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  int get now => widget.now();
  int get remaining => math.max(0, ((deadline - now) / 1000).ceil());

  Future<void> call(
    String command, [
    Map<String, dynamic> args = const {},
  ]) async {
    final current = ++request;
    ticker?.cancel();
    widget.onStatus?.call(RestStatus.unknown);
    try {
      final data = await RestTimer.channel.invokeMapMethod<String, dynamic>(
        command,
        {'owner': widget.owner, 'session': widget.session, ...args},
      );
      if (!mounted || current != request) return;
      if (data == null) throw StateError('Rest timer returned no status');
      setState(() {
        seconds = data['seconds'];
        deadline = data['deadline'];
        alerts = data['alerts'];
        exact = data['exact'];
        ready = true;
        problem = null;
      });
      final status = remaining > 0 ? RestStatus.running : RestStatus.idle;
      widget.onStatus?.call(status);
      if (status == RestStatus.running) {
        var displayed = remaining;
        ticker = Timer.periodic(const Duration(milliseconds: 250), (timer) {
          if (current != request) {
            timer.cancel();
            return;
          }
          final left = remaining;
          if (left == displayed && left > 0) return;
          displayed = left;
          if (left == 0) {
            timer.cancel();
            widget.onStatus?.call(RestStatus.idle);
          }
          if (mounted) setState(() {});
        });
      }
    } catch (error) {
      if (!mounted || current != request) return;
      setState(
        () => problem = error is PlatformException
            ? error.message ?? error.code
            : error.toString(),
      );
      widget.onStatus?.call(RestStatus.unavailable);
    }
  }

  Future<void> configure() async {
    final value = await showJournalSheet<int>(
      context,
      title: 'Rest duration',
      builder: (_) => _RestDuration(seconds),
    );
    if (!mounted || value == null) return;
    final adjusted = remaining > 0
        ? math.max(now, deadline + (value - seconds) * 1000)
        : null;
    await call('duration', {'seconds': value});
    if (adjusted != null && mounted) {
      await call('schedule', {'deadline': adjusted});
    }
  }

  @override
  Widget build(BuildContext context) {
    final left = remaining;
    final countdown = left > 0 ? restClock(left) : null;
    final dismiss = deadline != 0 && left == 0 && problem == null
        ? () => unawaited(call('clear'))
        : null;
    final controls = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: countdown == null
                    ? FilledButton.icon(
                        onPressed: ready && problem == null
                            ? () {
                                widget.onStart();
                                call('schedule', {
                                  'deadline': now + seconds * 1000,
                                });
                              }
                            : null,
                        icon: const Icon(Icons.timer_outlined),
                        label: Wrap(
                          spacing: 10,
                          children: [
                            const Text('Rest'),
                            Text(restClock(seconds)),
                          ],
                        ),
                      )
                    : Text('Duration · ${restClock(seconds)}'),
              ),
              IconButton(
                onPressed: ready ? configure : null,
                tooltip: 'Rest duration',
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
          if (!alerts || !exact)
            TextButton.icon(
              icon: const Icon(Icons.notifications_off_outlined),
              onPressed: () => call('access'),
              label: Text(
                alerts ? 'Allow precise rest alerts' : 'Enable rest alerts',
              ),
            ),
          if (problem != null) ...[
            Text(
              problem!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            TextButton.icon(
              icon: const Icon(Icons.refresh),
              onPressed: () => call('read'),
              label: const Text('Retry rest timer'),
            ),
          ],
        ],
      ),
    );
    return widget.builder?.call(controls, countdown, dismiss) ??
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (countdown != null) Text(countdown),
            if (dismiss != null)
              TextButton(
                onPressed: dismiss,
                child: const Text('Rest complete'),
              ),
            controls,
          ],
        );
  }
}

class _RestDuration extends StatefulWidget {
  const _RestDuration(this.seconds);
  final int seconds;

  @override
  State<_RestDuration> createState() => _RestDurationState();
}

class _RestDurationState extends State<_RestDuration> {
  late var input = restPresets.contains(widget.seconds)
      ? ''
      : '${widget.seconds}';
  String? error;

  void save() {
    final number = int.tryParse(input.trim());
    if (number != null && number >= 1 && number <= 3600) {
      Navigator.pop(context, number);
    } else {
      setState(() => error = 'Enter 1 to 3600 seconds.');
    }
  }

  Widget preset(int seconds) {
    final selected = seconds == widget.seconds;
    void choose() => Navigator.pop(context, seconds);
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(48, 56)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 8),
      ),
      textStyle: WidgetStatePropertyAll(
        Theme.of(context).textTheme.titleMedium!.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(restClock(seconds), semanticsLabel: '$seconds seconds'),
    );
    return Expanded(
      child: MergeSemantics(
        child: Semantics(
          selected: selected,
          child: selected
              ? FilledButton(style: style, onPressed: choose, child: label)
              : OutlinedButton(style: style, onPressed: choose, child: label),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      for (final row in [restPresets.take(3), restPresets.skip(3)])
        Row(spacing: 8, children: row.map(preset).toList()),
      const SizedBox(height: 4),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Expanded(
            child: TextFormField(
              initialValue: input,
              onChanged: (value) => input = value,
              onFieldSubmitted: (_) => save(),
              keyboardType: TextInputType.number,
              decoration: JournalInput(
                labelText: 'Custom seconds',
                helperText: '1 to 3600',
                errorText: error,
              ),
            ),
          ),
          FilledButton(
            style: const ButtonStyle(
              minimumSize: WidgetStatePropertyAll(Size(72, 56)),
            ),
            onPressed: save,
            child: const Text('Save'),
          ),
        ],
      ),
    ],
  );
}
