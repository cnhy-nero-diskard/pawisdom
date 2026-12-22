import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'journal_components.dart';
import 'journal_theme.dart';

enum RestStatus { unknown, running, idle, unavailable }

bool restBlocksUpdates(RestStatus status) => status != RestStatus.idle;

/// Common rests, from short accessory work to heavy sets.
const restPresets = [40, 60, 90, 120, 180, 300];

/// How long a finished rest stays on screen.
const restNotice = Duration(seconds: 4);

/// A rest that finished longer ago than this isn't news.
const restStale = Duration(minutes: 10);

String restClock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// [restClock] for a screen reader, which can take `1:30` for a time of day.
String restSpoken(int seconds) => [
  if (seconds >= 60) _count(seconds ~/ 60, 'minute'),
  if (seconds % 60 > 0) _count(seconds % 60, 'second'),
].join(' ');

String _count(int n, String unit) => '$n $unit${n == 1 ? '' : 's'}';

/// What the timer shows now, for a layout to place.
class RestView {
  const RestView({
    required this.start,
    required this.length,
    this.alerts,
    this.remaining = 0,
    this.left = 0,
    this.complete = false,
    this.spoken = false,
  });

  /// Starts a rest, or changes how long it lasts.
  final Widget start;

  /// Changes the length of a running rest.
  final Widget length;

  /// What the user has to fix, if anything.
  final Widget? alerts;

  /// The seconds left, or 0 when no rest is running.
  final int remaining;

  /// The share of the rest that remains, from 1 to 0.
  final double left;

  /// True for a moment after a rest finishes.
  final bool complete;

  /// Whether a screen reader hears the end of the rest from Android's alert.
  final bool spoken;

  bool get running => remaining > 0;

  /// The time left. A screen reader reads it on demand: it isn't a live
  /// region, so the passing seconds stay silent.
  Widget countdown([TextStyle? style]) => Text(
    restClock(remaining),
    semanticsLabel: 'Rest, ${restSpoken(remaining)} left',
    style: style,
  );
}

/// Tells a screen reader once that a rest finished. When Android's alert does,
/// it has nothing to read: the focus of a reader who was on the countdown lands
/// here and would say it again. Keep it mounted beside whatever shows the notice: a layout that
/// rebuilds the notice would otherwise announce it again.
class RestAnnouncement extends StatelessWidget {
  const RestAnnouncement(this.rest, {super.key});
  final RestView rest;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: !rest.spoken,
    label: rest.complete && !rest.spoken ? 'Rest complete' : '',
  );
}

class RestAnnouncementScope extends InheritedWidget {
  const RestAnnouncementScope({
    super.key,
    required this.visible,
    required super.child,
  });

  final bool visible;

  static bool visibleOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<RestAnnouncementScope>()
          ?.visible ??
      true;

  @override
  bool updateShouldNotify(RestAnnouncementScope oldWidget) =>
      visible != oldWidget.visible;
}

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
  final Widget Function(RestView rest)? builder;

  static int _now() => DateTime.now().millisecondsSinceEpoch;

  static const channel = MethodChannel('fitness_journal/rest');
  static Future<void> clear(String owner, String session) => channel
      .invokeMethod<dynamic>('clear', {'owner': owner, 'session': session})
      .then((_) {});

  @override
  State<RestTimer> createState() => _RestTimerState();
}

class _RestTimerState extends State<RestTimer> with WidgetsBindingObserver {
  Timer? ticker, notice;
  int seconds = 90;
  int deadline = 0;
  int announced = 0;
  bool alerts = true;
  bool exact = true;
  bool spoken = false;
  bool ready = false;
  bool announcementVisible = true;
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
    notice?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  int get now => widget.now();
  int get remaining => math.max(0, ((deadline - now) / 1000).ceil());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final currentRoute = ModalRoute.isCurrentOf(context);
    final wasVisible = announcementVisible;
    announcementVisible =
        RestAnnouncementScope.visibleOf(context) && currentRoute != false;
    if (!wasVisible && announcementVisible) {
      unawaited(call('read'));
    } else if (ready && remaining == 0) {
      announce();
    }
  }

  /// Announces a finished rest once, only while Today is the current surface.
  void announce() {
    final state = WidgetsBinding.instance.lifecycleState;
    if ((state != null && state != AppLifecycleState.resumed) ||
        !announcementVisible) {
      return;
    }
    // Every read returns the last deadline, even one from an earlier day.
    if (deadline == announced) return;
    if (now - deadline > restStale.inMilliseconds) return;
    announced = deadline;
    notice?.cancel();
    notice = Timer(restNotice, () => setState(() => notice = null));
    // A screen reader has now heard it, so a late alert would only repeat it.
    if (!spoken &&
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .accessibleNavigation) {
      unawaited(
        RestTimer.clear(widget.owner, widget.session).catchError((_) {}),
      );
    }
  }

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
        if (command == 'schedule') announced = 0;
        final nativeAnnounced = data['announced'];
        if (nativeAnnounced is int && nativeAnnounced != 0) {
          announced = nativeAnnounced;
        }
        alerts = data['alerts'];
        exact = data['exact'];
        spoken = data['spoken'] ?? false;
        ready = true;
        problem = null;
        if (remaining > 0) {
          notice?.cancel();
          notice = null;
        } else {
          announce();
        }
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
            announce();
          }
          if (mounted) setState(() {});
        });
      }
    } catch (_) {
      if (!mounted || current != request) return;
      setState(
        () => problem = 'The rest timer did not respond. Your note is safe.',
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
    final settings = ready ? configure : null;
    ButtonStyle half(BorderRadiusDirectional shape) => FilledButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      shape: RoundedRectangleBorder(borderRadius: shape),
      textStyle: Theme.of(context).textTheme.titleMedium!.copyWith(
        fontWeight: FontWeight.bold,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    const round = Radius.circular(24);
    final view = RestView(
      remaining: left,
      left: (left / seconds).clamp(0, 1).toDouble(),
      complete: notice != null,
      spoken: spoken,
      start: Row(
        spacing: 1,
        children: [
          Expanded(
            child: FilledButton(
              style: half(
                const BorderRadiusDirectional.horizontal(start: round),
              ),
              onPressed: ready && problem == null
                  ? () {
                      widget.onStart();
                      call('schedule', {'deadline': now + seconds * 1000});
                    }
                  : null,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  spacing: 8,
                  children: [
                    const Text('Rest'),
                    Text(
                      restClock(seconds),
                      semanticsLabel: restSpoken(seconds),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // One stop for a screen reader, named by the tooltip.
          MergeSemantics(
            child: Tooltip(
              message: 'Rest duration',
              child: FilledButton(
                style: half(
                  const BorderRadiusDirectional.horizontal(end: round),
                ),
                onPressed: settings,
                child: const Icon(Icons.expand_more),
              ),
            ),
          ),
        ],
      ),
      length: Tooltip(
        message: 'Rest duration',
        excludeFromSemantics: true,
        child: TextButton.icon(
          onPressed: settings,
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.expand_more),
          label: Text(
            'Rest length ${restClock(seconds)}',
            semanticsLabel: 'Rest length ${restSpoken(seconds)}',
          ),
        ),
      ),
      alerts: alerts && exact && problem == null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!alerts || !exact)
                  TextButton.icon(
                    icon: const Icon(Icons.notifications_off_outlined),
                    onPressed: () => call('access'),
                    label: Text(
                      alerts
                          ? 'Rest alerts can be late · Allow precise alerts'
                          : 'Rest alerts are off · Enable',
                    ),
                  ),
                if (problem != null) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: JournalNotice(JournalStatus.error, problem!),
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
    return widget.builder?.call(view) ??
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (view.running) view.countdown(),
            if (view.complete) const Text('Rest complete'),
            view.running ? view.length : view.start,
            ?view.alerts,
          ],
        );
  }
}

/// The height shared by the planned sets and the countdown, so that the note
/// stays still when one replaces the other.
double restSlot(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(82);

/// A running rest beside the target it leads to. The fill drains with time.
class RestCard extends StatelessWidget {
  const RestCard(this.rest, {super.key, this.target, this.plannedSet});
  final RestView rest;
  final String? target, plannedSet;

  @override
  Widget build(BuildContext context) {
    final roles = JournalRoles.of(context);
    final text = Theme.of(context).textTheme;
    final spent = Color.lerp(roles.accent, roles.header, .28)!;
    Widget fit(Widget child, AlignmentGeometry alignment) =>
        FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child);
    // One stop for a screen reader: the time left, then the target.
    return Semantics(
      container: true,
      child: Container(
        height: restSlot(context),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: AlignmentDirectional.centerStart,
            end: AlignmentDirectional.centerEnd,
            colors: [roles.accent, roles.accent, spent, spent],
            stops: [0, rest.left, rest.left, 1],
          ),
        ),
        child: DefaultTextStyle(
          style: text.labelLarge!.copyWith(color: roles.onAccent),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                flex: 5,
                child: fit(
                  rest.countdown(
                    text.displayMedium!.copyWith(color: roles.onAccent),
                  ),
                  AlignmentDirectional.centerStart,
                ),
              ),
              if (target != null)
                Expanded(
                  flex: 5,
                  child: fit(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plannedSet == null
                              ? 'Planned'
                              : 'Planned · $plannedSet',
                        ),
                        Text(
                          target!,
                          style: text.titleLarge!.copyWith(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.bold,
                            color: roles.onAccent,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    AlignmentDirectional.centerEnd,
                  ),
                ),
            ],
          ),
        ),
      ),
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
