import 'dart:math' as math;
import 'dart:ui' show FlutterView, lerpDouble;

import 'package:material_ui/material_ui.dart';

import 'journal_components.dart' show journalLarge;
import 'journal_motion.dart';
import 'journal_theme.dart';
import 'rest_timer.dart';

class TodayEditor extends StatefulWidget {
  const TodayEditor({
    super.key,
    required this.note,
    required this.onChanged,
    required this.onFinish,
    required this.onRoutine,
    required this.onContext,
    required this.rest,
    required this.details,
    this.status,
    this.exercise,
    this.position,
    this.next,
    this.onNext,
    this.target,
    this.guidance,
  });

  final TextEditingController note;
  final ValueChanged<String> onChanged;
  final VoidCallback? onFinish, onNext;
  final VoidCallback onRoutine, onContext;
  final RestView rest;

  /// The active exercise, and its place in the routine, such as `3 of 12`.
  final String? exercise, position;
  final String? next;
  final String? target;
  final Widget details;

  /// The active exercise's plan. It shows the countdown during rest.
  final Widget? guidance;

  /// Builds the sync status, in brief when Rest shares its line.
  final Widget Function(bool brief)? status;

  @override
  State<TodayEditor> createState() => _TodayEditorState();
}

class _TodayEditorState extends State<TodayEditor>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final focus = FocusNode();

  /// 1 shows the full layout, 0 the typing layout.
  late final layout = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 240),
  )..addStatusListener(keepCaretVisible);
  late final shown = CurvedAnimation(
    parent: layout,
    curve: Curves.easeInOutCubic,
  );

  late FlutterView view;
  bool current = true;
  bool still = false;
  double inset = 0, peak = 0;
  bool keyboard = false;
  bool typing = false;

  /// The user closed the keyboard and the note kept its focus.
  bool dismissed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    view = View.of(context);
    // The scope tells of dialogs above the journal's own navigator.
    current =
        (ModalRoute.isCurrentOf(context) ?? true) &&
        RestAnnouncementScope.visibleOf(context);
    still = journalStill(context);
    follow();
  }

  // Metrics change on every frame of the keyboard's movement. Reading them
  // here, not through MediaQuery, rebuilds the editor only when it opens or
  // closes.
  @override
  void didChangeMetrics() {
    if (follow()) setState(() {});
  }

  /// Follows the keyboard, and reports whether the editor has to rebuild.
  bool follow() {
    final next = view.viewInsets.bottom;
    final before = (typing, dismissed);
    if (next > inset) {
      keyboard = true;
      dismissed = false;
      peak = math.max(peak, next);
    } else if (next < peak / 2) {
      // Expand while the keyboard leaves, not after it has gone.
      keyboard = false;
    }
    if (next == 0) {
      if (inset > 0) dismissed = focus.hasFocus;
      peak = 0;
    }
    inset = next;
    typing = keyboard && current;
    if (typing != before.$1) {
      if (still) {
        layout.value = typing ? 0 : 1;
      } else {
        typing ? layout.reverse() : layout.forward();
      }
    }
    return before != (typing, dismissed);
  }

  EditableTextState? get editable =>
      focus.context?.findAncestorStateOfType<EditableTextState>();

  /// The header above the note has collapsed, so the caret may have moved out.
  void keepCaretVisible(AnimationStatus status) {
    if (status != AnimationStatus.dismissed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !focus.hasFocus) return;
      editable?.bringIntoView(widget.note.selection.extent);
    });
  }

  void writeAtEnd() {
    widget.note.selection = TextSelection.collapsed(
      offset: widget.note.text.length,
    );
    editable?.requestKeyboard();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    shown.dispose();
    layout.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final roles = JournalRoles.of(context);
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final resting = widget.rest.running;
    final complete = widget.rest.complete;
    final large = journalLarge(context);
    final exercise = widget.exercise;
    final target = widget.target;
    final headerButton = TextButton.styleFrom(
      foregroundColor: roles.onHeader,
      disabledForegroundColor: roles.onHeader.withValues(alpha: .65),
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    );
    final next = widget.next == null
        ? const SizedBox.shrink()
        : Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              style: headerButton,
              onPressed: widget.onNext,
              child: Text(
                'Next · ${widget.next}',
                maxLines: large ? null : 1,
                overflow: large ? null : TextOverflow.ellipsis,
              ),
            ),
          );
    final compact = typing && (exercise != null || resting);
    Widget title(String text, TextStyle style) => Expanded(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(text, style: style.copyWith(color: roles.onHeader)),
      ),
    );
    final header = DecoratedBox(
      decoration: BoxDecoration(
        color: roles.header,
        // Covers the seam above the training header at fractional pixel ratios.
        boxShadow: [BoxShadow(color: roles.header, offset: const Offset(0, 1))],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Stack(
                alignment: AlignmentDirectional.centerStart,
                children: [
                  // Below the line, so touch exploration finds its buttons.
                  Positioned.fill(child: RestAnnouncement(widget.rest)),
                  AnimatedSwitcher(
                    duration: journalDuration(context, layout.duration!),
                    child: SizedBox(
                      key: ValueKey(compact),
                      height: 48,
                      child: compact
                          // Side by side, large text would leave the name too
                          // little room to read.
                          ? Flex(
                              direction: large
                                  ? Axis.vertical
                                  : Axis.horizontal,
                              crossAxisAlignment: large
                                  ? CrossAxisAlignment.start
                                  : CrossAxisAlignment.center,
                              children: [
                                title(
                                  exercise ?? 'Pawisdom',
                                  theme.textTheme.titleMedium!,
                                ),
                                if (complete)
                                  _RestPill.complete
                                else if (resting)
                                  _RestPill([
                                    widget.rest.countdown(),
                                    if (target != null) Text(target),
                                  ]),
                              ],
                            )
                          // Fades behind a finished rest but stays for a
                          // screen reader, whose focus would otherwise move
                          // to the notice and read it a second time.
                          : IgnorePointer(
                              ignoring: complete,
                              child: AnimatedOpacity(
                                opacity: complete ? 0 : 1,
                                alwaysIncludeSemantics: true,
                                duration: journalDuration(
                                  context,
                                  layout.duration!,
                                ),
                                child: Row(
                                  children: [
                                    if (exercise != null) ...[
                                      _Position(
                                        widget.position ?? 'Routine',
                                        onPressed: widget.onRoutine,
                                        shrink: large,
                                      ),
                                      if (!large) Expanded(child: next),
                                    ] else ...[
                                      Image.asset(
                                        'assets/icon/pawisdom_foreground_1024.png',
                                        width: 48,
                                        height: 48,
                                        excludeFromSemantics: true,
                                      ),
                                      title(
                                        'Pawisdom',
                                        theme.textTheme.headlineLarge!,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                    ),
                  ),
                  // The line keeps its height, so a finished rest comes and
                  // goes without moving the note.
                  if (!compact)
                    AnimatedSwitcher(
                      duration: journalDuration(context, layout.duration!),
                      child: complete
                          ? const Row(children: [_RestPill.complete])
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
            _Finish(onPressed: widget.onFinish, large: scaler.scale(16) > 24),
          ],
        ),
      ),
    );
    final trainingHeader = Container(
      color: roles.header,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: TextButtonTheme(
        data: TextButtonThemeData(style: headerButton),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (exercise == null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton(
                  style: headerButton.copyWith(
                    side: WidgetStatePropertyAll(
                      BorderSide(color: roles.onHeader),
                    ),
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 20),
                    ),
                  ),
                  onPressed: widget.onRoutine,
                  child: const Text('Choose routine'),
                ),
              )
            else if (large)
              next,
            if (widget.guidance case final guidance?)
              guidance
            else ...[
              if (exercise != null) ExerciseTitle(exercise),
              if (resting) ...[
                const SizedBox(height: 12),
                RestCard(widget.rest, target: target),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: widget.rest.length,
                ),
              ],
            ],
          ],
        ),
      ),
    );
    final line = scaler.scale(18) * 2;
    final page = (MediaQuery.sizeOf(context).height / 2 / line)
        .floorToDouble()
        .clamp(4.0, exercise == null ? 12.0 : 4.0);
    final field = Semantics(
      label: 'Workout note',
      child: TextField(
        key: const ValueKey('workout-note'),
        controller: widget.note,
        focusNode: focus,
        // Closing a dialog hands focus back to the note, which would reopen a
        // keyboard the user had closed.
        canRequestFocus: current || !dismissed,
        maxLines: null,
        onChanged: widget.onChanged,
        cursorHeight: line * .64,
        style: const TextStyle(
          fontSize: 18,
          height: 2,
          leadingDistribution: TextLeadingDistribution.even,
        ),
        decoration: const InputDecoration(
          hintText: 'Try “Row 40kg 10,10,8”',
          border: InputBorder.none,
          isCollapsed: true,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DefaultTextStyle(
          style: theme.textTheme.titleMedium!.copyWith(
            color: roles.onAccent,
            fontWeight: FontWeight.bold,
          ),
          child: header,
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Collapse(shown, child: _Resize(child: trainingHeader)),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ExcludeSemantics(
                        child: Text(
                          'Workout note',
                          style: theme.textTheme.titleLarge!.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        excludeFromSemantics: true,
                        onTap: writeAtEnd,
                        child: AnimatedBuilder(
                          animation: shown,
                          child: Align(
                            alignment: Alignment.topLeft,
                            heightFactor: 1,
                            child: field,
                          ),
                          builder: (context, child) => ConstrainedBox(
                            key: const ValueKey('note-page'),
                            constraints: BoxConstraints(
                              minHeight:
                                  line * lerpDouble(4, page, shown.value)!,
                            ),
                            child: CustomPaint(
                              painter: _Rules(roles.divider, line),
                              child: child,
                            ),
                          ),
                        ),
                      ),
                      widget.details,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        _NoteBar(
          onContext: widget.onContext,
          status: widget.status?.call(!typing && !resting && !large),
          rest: resting ? null : widget.rest.start,
          shown: shown,
          large: large,
        ),
        if (widget.rest.alerts case final alerts?)
          _Collapse(shown, child: _Alerts(child: alerts)),
      ],
    );
  }
}

/// The active exercise's name in the training header.
class ExerciseTitle extends StatelessWidget {
  const ExerciseTitle(this.name, {super.key});
  final String name;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      name,
      key: const ValueKey('active-exercise'),
      style: Theme.of(context).textTheme.headlineMedium!.copyWith(
        fontWeight: FontWeight.bold,
        height: 1.15,
        color: JournalRoles.of(context).onHeader,
      ),
    ),
  );
}

/// The exercise's place in the routine, which opens the routine's list.
class _Position extends StatelessWidget {
  const _Position(this.label, {required this.onPressed, required this.shrink});
  final String label;
  final VoidCallback onPressed;

  /// Large text may need the label to fit what Finish leaves.
  final bool shrink;

  @override
  Widget build(BuildContext context) {
    final color = JournalRoles.of(context).onHeader;
    return Flexible(
      flex: shrink ? 1 : 0,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 4),
        child: MergeSemantics(
          child: Tooltip(
            message: 'Routine',
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: color,
                side: BorderSide(color: color.withValues(alpha: .5)),
                minimumSize: const Size(48, 38),
                padding: const EdgeInsetsDirectional.only(start: 14, end: 8),
              ),
              onPressed: onPressed,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.expand_more, size: 20),
              label: shrink
                  ? FittedBox(fit: BoxFit.scaleDown, child: Text(label))
                  : Text(label),
            ),
          ),
        ),
      ),
    );
  }
}

/// The rest timer on the header's single line.
class _RestPill extends StatelessWidget {
  const _RestPill(this.children);
  final List<Widget> children;

  /// The notice of a finished rest. RestAnnouncement speaks for it.
  static const complete = _RestPill([
    Icon(Icons.check, size: 18),
    ExcludeSemantics(child: Text('Rest complete')),
  ]);

  @override
  Widget build(BuildContext context) {
    final roles = JournalRoles.of(context);
    // Below the name of the exercise, both get half the height of the line.
    final large = journalLarge(context);
    return Flexible(
      flex: large ? 1 : 2,
      child: Semantics(
        container: true,
        child: Container(
          margin: EdgeInsets.only(left: large ? 0 : 6),
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: large ? 2 : 6),
          decoration: BoxDecoration(
            color: roles.accent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: IconTheme.merge(
              data: IconThemeData(color: roles.onAccent),
              child: Row(spacing: 8, children: children),
            ),
          ),
        ),
      ),
    );
  }
}

/// Eases the note into place when the rest countdown comes and goes.
class _Resize extends StatelessWidget {
  const _Resize({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => journalStill(context)
      ? child
      : AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: child,
        );
}

/// Ends the workout. Mint is kept for rest and progress, so this is ivory.
class _Finish extends StatelessWidget {
  const _Finish({required this.onPressed, required this.large});
  final VoidCallback? onPressed;

  /// Large text leaves less room on a narrow screen.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final roles = JournalRoles.of(context);
    final disabled = roles.onHeader.withValues(alpha: .65);
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: roles.onHeader,
        foregroundColor: roles.header,
        disabledBackgroundColor: Colors.transparent,
        disabledForegroundColor: disabled,
        side: onPressed == null ? BorderSide(color: disabled) : null,
        minimumSize: const Size(48, 38),
        tapTargetSize: MaterialTapTargetSize.padded,
        padding: EdgeInsets.symmetric(horizontal: large ? 10 : 18),
        textStyle: Theme.of(context).textTheme.titleMedium!
            .copyWith(fontWeight: FontWeight.bold),
      ),
      onPressed: onPressed,
      child: const Text('Finish'),
    );
  }
}

/// Holds what must stay put while the note grows.
class _NoteBar extends StatelessWidget {
  const _NoteBar({
    required this.onContext,
    required this.status,
    required this.rest,
    required this.shown,
    required this.large,
  });
  final VoidCallback onContext;
  final Widget? status, rest;
  final Animation<double> shown;

  /// Large text gives Rest its own line.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final rest = this.rest;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: JournalRoles.of(context).divider.withValues(alpha: .6),
          ),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Tooltip(
                message: 'Training context',
                excludeFromSemantics: true,
                child: TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: onContext,
                  icon: const Icon(Icons.add),
                  label: const Text('Context'),
                ),
              ),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: Stack(
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: status,
                      ),
                      if (rest != null && !large)
                        // Leaves room for the status icon.
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 28),
                          child: _Fade(shown, child: rest),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (rest != null && large)
            _Collapse(
              shown,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 12),
                child: rest,
              ),
            ),
        ],
      ),
    );
  }
}

/// Fades its child out as [shown] falls to 0, then takes it out of reach.
class _Fade extends StatelessWidget {
  const _Fade(this.shown, {required this.child});
  final Animation<double> shown;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: shown,
    child: FadeTransition(opacity: shown, child: child),
    builder: (context, child) =>
        Offstage(offstage: shown.value == 0, child: child),
  );
}

/// Folds its child away as [shown] falls to 0, without laying it out again.
class _Collapse extends StatelessWidget {
  const _Collapse(this.shown, {required this.child});
  final Animation<double> shown;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: shown,
    child: child,
    builder: (context, child) => Offstage(
      offstage: shown.value == 0,
      child: ClipRect(
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: shown.value,
          child: child,
        ),
      ),
    ),
  );
}

class _Alerts extends StatelessWidget {
  const _Alerts({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .3,
    ),
    child: SingleChildScrollView(child: child),
  );
}

class _Rules extends CustomPainter {
  const _Rules(this.color, this.height);
  final Color color;
  final double height;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: .6);
    // Draw from the top, so the rules hold still while the page changes height.
    for (var y = height * .9; y < size.height; y += height) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_Rules old) => color != old.color || height != old.height;
}
