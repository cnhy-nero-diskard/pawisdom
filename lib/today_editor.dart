import 'dart:math' as math;
import 'dart:ui' show FlutterView, lerpDouble;

import 'package:material_ui/material_ui.dart';

import 'journal_theme.dart';

class TodayEditor extends StatefulWidget {
  const TodayEditor({
    super.key,
    required this.note,
    required this.onChanged,
    required this.onFinish,
    required this.onRoutine,
    required this.onContext,
    required this.controls,
    required this.countdown,
    required this.details,
    this.restComplete = false,
    this.status,
    this.exercise,
    this.target,
    this.guidance,
    this.next,
  });

  final TextEditingController note;
  final ValueChanged<String> onChanged;
  final VoidCallback? onFinish;
  final VoidCallback onRoutine, onContext;
  final String? exercise, target, countdown;

  /// True for a moment after a rest finishes.
  final bool restComplete;
  final Widget controls, details;
  final Widget? guidance, next, status;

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
    current = ModalRoute.isCurrentOf(context) ?? true;
    still = MediaQuery.disableAnimationsOf(context);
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
    final countdown = widget.countdown;
    final complete = widget.restComplete;
    final exercise = widget.exercise;
    final target = widget.target;
    final headerButton = TextButton.styleFrom(
      foregroundColor: roles.onHeader,
      disabledForegroundColor: roles.onHeader.withValues(alpha: .65),
      minimumSize: const Size(48, 48),
    );
    final compact = typing && (exercise != null || countdown != null);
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
              child: AnimatedSwitcher(
                duration: still ? Duration.zero : layout.duration!,
                child: SizedBox(
                  key: ValueKey((compact, complete)),
                  height: 48,
                  child: Row(
                    children: [
                      if (compact)
                        title(
                          exercise ?? 'Pawisdom',
                          theme.textTheme.titleMedium!,
                        )
                      else if (!complete) ...[
                        Image.asset(
                          'assets/icon/pawisdom_foreground_1024.png',
                          width: 48,
                          height: 48,
                          excludeFromSemantics: true,
                        ),
                        title('Pawisdom', theme.textTheme.headlineLarge!),
                      ],
                      // The line keeps its height, so a finished rest comes
                      // and goes without moving the note.
                      if (complete)
                        _RestPill([
                          const Icon(Icons.check, size: 18),
                          Semantics(
                            liveRegion: true,
                            child: const Text('Rest complete'),
                          ),
                        ])
                      else if (compact && countdown != null)
                        _RestPill([
                          Text(countdown),
                          if (target != null) Text(target),
                        ]),
                    ],
                  ),
                ),
              ),
            ),
            _Finish(onPressed: widget.onFinish, large: scaler.scale(16) > 24),
          ],
        ),
      ),
    );
    final trainingHeader = Container(
      color: roles.header,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                style: headerButton.copyWith(
                  side: WidgetStatePropertyAll(
                    BorderSide(color: roles.onHeader),
                  ),
                ),
                onPressed: widget.onRoutine,
                child: Text(
                  exercise == null ? 'Choose routine' : 'Change routine',
                ),
              ),
              if (widget.next != null)
                TextButtonTheme(
                  data: TextButtonThemeData(style: headerButton),
                  child: widget.next!,
                ),
            ],
          ),
          if (exercise != null)
            Text(
              exercise,
              key: const ValueKey('active-exercise'),
              style: theme.textTheme.headlineSmall!.copyWith(
                fontWeight: FontWeight.bold,
                color: roles.onHeader,
              ),
            ),
          if (countdown != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: roles.accent,
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    countdown,
                    style: theme.textTheme.displayMedium!.copyWith(
                      color: roles.onAccent,
                    ),
                  ),
                  if (target != null)
                    Text(
                      'Planned\n$target',
                      style: theme.textTheme.titleMedium!.copyWith(
                        color: roles.onAccent,
                      ),
                    ),
                ],
              ),
            ),
        ],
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
                _Collapse(
                  shown,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Resize(
                        still: still,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            trainingHeader,
                            if (countdown != null) widget.controls,
                          ],
                        ),
                      ),
                      ?widget.guidance,
                    ],
                  ),
                ),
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
        _NoteBar(onContext: widget.onContext, status: widget.status),
        if (countdown == null)
          _Collapse(shown, child: _RestDock(child: widget.controls)),
      ],
    );
  }
}

/// The rest timer on the header's single line.
class _RestPill extends StatelessWidget {
  const _RestPill(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final roles = JournalRoles.of(context);
    return Flexible(
      flex: 2,
      child: Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.all(6),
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
    );
  }
}

/// Eases the note into place when the rest countdown comes and goes.
class _Resize extends StatelessWidget {
  const _Resize({required this.still, required this.child});
  final bool still;
  final Widget child;

  @override
  Widget build(BuildContext context) => still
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

  /// Large text leaves no room for the icon on a narrow screen.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final roles = JournalRoles.of(context);
    final disabled = roles.onHeader.withValues(alpha: .65);
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: roles.onHeader,
        foregroundColor: roles.header,
        disabledBackgroundColor: Colors.transparent,
        disabledForegroundColor: disabled,
        side: onPressed == null ? BorderSide(color: disabled) : null,
        minimumSize: Size(large ? 48 : 112, 48),
        padding: EdgeInsets.symmetric(horizontal: large ? 10 : 20),
        textStyle: Theme.of(context).textTheme.titleMedium!
            .copyWith(fontWeight: FontWeight.bold),
      ),
      onPressed: onPressed,
      icon: large ? null : const Icon(Icons.flag),
      label: const Text('Finish'),
    );
  }
}

/// Holds what must stay put while the note grows.
class _NoteBar extends StatelessWidget {
  const _NoteBar({required this.onContext, required this.status});
  final VoidCallback onContext;
  final Widget? status;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(
          color: JournalRoles.of(context).divider.withValues(alpha: .6),
        ),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.only(left: 4, right: 16),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: onContext,
                icon: const Icon(Icons.add),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Training context'),
                ),
              ),
            ),
          ),
          ?status,
        ],
      ),
    ),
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

class _RestDock extends StatelessWidget {
  const _RestDock({required this.child});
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
