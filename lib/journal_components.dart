import 'package:material_ui/material_ui.dart';

import 'journal_theme.dart';

AnimationStyle? _motion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ? AnimationStyle.noAnimation : null;

ButtonStyle _style(BuildContext context, {bool onAccent = false}) {
  final roles = JournalRoles.of(context);
  return ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
    animationDuration: _motion(context)?.duration,
    side: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(
              color: onAccent ? roles.onAccent : roles.focus,
              width: 3,
              strokeAlign: BorderSide.strokeAlignOutside,
            )
          : BorderSide.none,
    ),
  );
}

class JournalHeader extends StatelessWidget {
  const JournalHeader(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) {
    final r = JournalRoles.of(context);
    return ColoredBox(
      color: r.header,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Image.asset(
              'assets/icon/pawisdom_foreground_1024.png',
              width: 48,
              height: 48,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                header: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.headlineLarge!
                        .copyWith(color: r.onHeader),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The same outline for editable, validated and dropdown fields.
class JournalInput extends InputDecoration {
  const JournalInput({
    required super.labelText,
    super.hintText,
    super.errorText,
    super.focusedBorder,
    super.helperText,
  }) : super(
         border: const OutlineInputBorder(),
         errorMaxLines: 4,
         helperMaxLines: 3,
         hintMaxLines: 3,
       );
}

class JournalField extends StatelessWidget {
  const JournalField(
    this.label, {
    super.key,
    this.controller,
    this.error,
    this.enabled = true,
  });
  final String label;
  final TextEditingController? controller;
  final String? error;
  final bool enabled;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    decoration: JournalInput(
      labelText: label,
      errorText: error,
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: JournalRoles.of(context).focus, width: 3),
      ),
    ),
  );
}

class JournalRow extends StatelessWidget {
  const JournalRow(
    this.label, {
    super.key,
    required this.onPressed,
    this.selected = false,
    this.icon,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool selected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final r = JournalRoles.of(context);
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: TextButton(
          onPressed: onPressed,
          style: _style(context).copyWith(
            alignment: AlignmentDirectional.centerStart,
            shape: const WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
            ),
            backgroundColor: selected ? WidgetStatePropertyAll(r.accent) : null,
            foregroundColor: selected
                ? WidgetStatePropertyAll(r.onAccent)
                : onPressed == null
                ? WidgetStatePropertyAll(r.divider)
                : null,
          ),
          child: Row(
            children: [
              if (icon != null) ...[Icon(icon), const SizedBox(width: 16)],
              Expanded(child: Text(label)),
              if (icon != null) const Icon(Icons.chevron_right),
              if (selected) const Icon(Icons.check),
            ],
          ),
        ),
      ),
    );
  }
}

class JournalSourceRow extends StatelessWidget {
  const JournalSourceRow(
    this.source,
    this.detail, {
    super.key,
    required this.onPressed,
  });
  final String source, detail;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) =>
      JournalRow('$source · $detail', onPressed: onPressed);
}

class JournalMetric extends StatelessWidget {
  const JournalMetric(this.value, this.unit, {super.key});
  final String value, unit;

  @override
  Widget build(BuildContext context) {
    final r = JournalRoles.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: r.accent,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(12),
      alignment: AlignmentDirectional.centerStart,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            text: value,
            style: text.displayMedium!.copyWith(color: r.onAccent),
            children: [
              TextSpan(
                text: ' $unit',
                style: text.bodyLarge!.copyWith(color: r.onAccent),
              ),
            ],
          ),
          maxLines: 1,
        ),
      ),
    );
  }
}

enum JournalStatus { loading, empty, success, warning, error }

class JournalNotice extends StatelessWidget {
  const JournalNotice(this.status, this.message, {super.key});
  final JournalStatus status;
  final String message;

  @override
  Widget build(BuildContext context) {
    final r = JournalRoles.of(context);
    final (label, color) = switch (status) {
      JournalStatus.loading => ('Loading', r.ink),
      JournalStatus.empty => ('No entries', r.ink),
      JournalStatus.success => ('Success', r.success),
      JournalStatus.warning => ('Warning', r.warning),
      JournalStatus.error => ('Error', r.error),
    };
    return Semantics(
      liveRegion: true,
      child: Text(
        '$label · $message',
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class JournalFooter extends StatelessWidget {
  const JournalFooter(
    this.label, {
    super.key,
    required this.onPressed,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.all(16),
      child: Semantics(
        liveRegion: busy,
        child: FilledButton(
          style: _style(context).copyWith(
            foregroundColor: busy || onPressed == null
                ? WidgetStatePropertyAll(JournalRoles.of(context).ink)
                : null,
          ),
          onPressed: busy ? null : onPressed,
          child: Text(busy ? 'Busy · $label' : label),
        ),
      ),
    ),
  );
}

Future<bool?> showJournalConfirmation(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) => showDialog<bool>(
  context: context,
  animationStyle: _motion(context),
  builder: (context) => AlertDialog(
    scrollable: true,
    title: Text(title),
    content: Text(message),
    actions: [
      TextButton(
        autofocus: true,
        style: _style(context),
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: _style(context),
        onPressed: () => Navigator.pop(context, true),
        child: Text(action),
      ),
    ],
  ),
);

Future<T?> showJournalSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  sheetAnimationStyle: _motion(context),
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          const SizedBox(height: 12),
          builder(context),
        ],
      ),
    ),
  ),
);

class JournalBanner extends StatelessWidget {
  const JournalBanner(this.message, {super.key, required this.dismiss});
  final String message;
  final VoidCallback dismiss;

  @override
  Widget build(BuildContext context) {
    final r = JournalRoles.of(context);
    return ColoredBox(
      color: r.accent,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(message, style: TextStyle(color: r.onAccent)),
            ),
            TextButton(
              style: _style(
                context,
                onAccent: true,
              ).copyWith(foregroundColor: WidgetStatePropertyAll(r.onAccent)),
              onPressed: dismiss,
              child: const Text('Dismiss'),
            ),
          ],
        ),
      ),
    );
  }
}

void showJournalFeedback(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
    snackBarAnimationStyle: _motion(context),
  );
}
