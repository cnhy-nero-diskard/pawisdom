import 'package:material_ui/material_ui.dart';

import 'journal_theme.dart';

class TodayEditor extends StatelessWidget {
  const TodayEditor({
    super.key,
    required this.note,
    required this.onChanged,
    required this.onFinish,
    required this.onRoutine,
    required this.controls,
    required this.countdown,
    required this.details,
    this.exercise,
    this.target,
    this.guidance,
    this.next,
  });

  final TextEditingController note;
  final ValueChanged<String> onChanged;
  final VoidCallback? onFinish;
  final VoidCallback onRoutine;
  final String? exercise, target, countdown;
  final Widget controls, details;
  final Widget? guidance, next;

  @override
  Widget build(BuildContext context) {
    final roles = JournalRoles.of(context);
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final running = countdown != null;
    final theme = Theme.of(context);
    final headerButton = TextButton.styleFrom(
      foregroundColor: roles.onHeader,
      disabledForegroundColor: roles.onHeader.withValues(alpha: .65),
      minimumSize: const Size(48, 48),
    );
    final header = ColoredBox(
      color: roles.header,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            if (!typing)
              Image.asset(
                'assets/icon/pawisdom_foreground_1024.png',
                width: 48,
                height: 48,
                excludeFromSemantics: true,
              ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  typing ? exercise ?? 'Workout note' : 'Pawisdom',
                  style:
                      (typing
                              ? theme.textTheme.titleMedium
                              : theme.textTheme.headlineLarge)!
                          .copyWith(color: roles.onHeader),
                ),
              ),
            ),
            if (typing && running)
              Flexible(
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
                    child: Row(
                      spacing: 8,
                      children: [
                        Text(countdown!),
                        if (target != null) Text(target!),
                      ],
                    ),
                  ),
                ),
              ),
            TextButton(
              style: headerButton,
              onPressed: onFinish,
              child: const Text('Finish'),
            ),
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
                onPressed: onRoutine,
                child: Text(
                  exercise == null ? 'Choose routine' : 'Change routine',
                ),
              ),
              if (next != null)
                TextButtonTheme(
                  data: TextButtonThemeData(style: headerButton),
                  child: next!,
                ),
            ],
          ),
          if (exercise != null)
            Text(
              exercise!,
              key: const ValueKey('active-exercise'),
              style: theme.textTheme.headlineSmall!.copyWith(
                fontWeight: FontWeight.bold,
                color: roles.onHeader,
              ),
            ),
          if (running)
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
                    countdown!,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DefaultTextStyle(
          style: TextStyle(
            color: roles.onAccent,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
          child: header,
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, size) {
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Offstage(
                      offstage: typing,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          trainingHeader,
                          if (running) controls,
                          ?guidance,
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CustomPaint(
                            painter: _Rules(
                              roles.divider,
                              MediaQuery.textScalerOf(context).scale(18) * 2,
                            ),
                            child: TextField(
                              controller: note,
                              minLines: typing
                                  ? 4
                                  : exercise != null
                                  ? 3
                                  : (size.maxHeight / 36).floor().clamp(4, 12),
                              maxLines: null,
                              onChanged: onChanged,
                              style: const TextStyle(fontSize: 18, height: 2),
                              decoration: InputDecoration(
                                labelText: 'Workout note',
                                floatingLabelBehavior:
                                    FloatingLabelBehavior.always,
                                floatingLabelStyle: theme
                                    .textTheme
                                    .headlineLarge!
                                    .copyWith(color: theme.colorScheme.primary),
                                hintText: 'Try “Row 40kg 10,10,8”',
                                alignLabelWithHint: true,
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                          details,
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (!typing && !running) _RestDock(child: controls),
      ],
    );
  }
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
    for (var y = size.height - 1; y > height; y -= height) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_Rules old) => color != old.color || height != old.height;
}
