import 'package:material_ui/material_ui.dart';

import 'failure.dart';
import 'journal_motion.dart';
import 'journal_theme.dart';

/// The shared touch size and focus ring for any button.
ButtonStyle journalButton(BuildContext context, {bool onAccent = false}) {
  final roles = JournalRoles.of(context);
  return ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
    animationDuration: journalAnimation(context)?.duration,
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

/// [journalButton] for an outlined button, which keeps its border at rest.
ButtonStyle journalOutline(BuildContext context) {
  final style = journalButton(context);
  return style.copyWith(
    side: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? style.side!.resolve(states)
          : BorderSide(color: JournalRoles.of(context).divider),
    ),
  );
}

class JournalHeader extends StatelessWidget {
  const JournalHeader(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: JournalRoles.of(context).header,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: JournalBrand(title),
    ),
  );
}

/// The nib beside a title, for use on the header color.
class JournalBrand extends StatelessWidget {
  const JournalBrand(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => Row(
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
                  .copyWith(color: JournalRoles.of(context).onHeader),
            ),
          ),
        ),
      ),
    ],
  );
}

/// The round symbol above an empty, failed or finished state.
class JournalMark extends StatelessWidget {
  const JournalMark(this.icon, {super.key});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: 36,
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
      child: Icon(icon, size: 36),
    );
  }
}

/// The same outline for editable, validated and dropdown fields.
///
/// Its label shrinks to fit a narrow field in large text. Flutter's own label
/// would end in an ellipsis.
class JournalInput extends InputDecoration {
  JournalInput({
    required String labelText,
    super.hintText,
    super.errorText,
    super.focusedBorder,
    super.helperText,
    super.alignLabelWithHint,
  }) : super(
         label: JournalFit(labelText),
         border: const OutlineInputBorder(),
         errorMaxLines: 8,
         helperMaxLines: 8,
         hintMaxLines: 8,
       );
}

/// How a screen reader says [text] when a question mark in it stands for a
/// missing value, which it would skip. Null when nothing is missing.
String? journalSpoken(String text) {
  final spoken = text
      .replaceAll('? ?', 'unknown weight')
      .replaceAll('? ×', 'unknown unit ×')
      .replaceAllMapped(
        RegExp(r'(^|[\s,(])\?(?=$|[\s,)])', multiLine: true),
        (m) => '${m[1]}unknown',
      );
  return spoken == text ? null : spoken;
}

/// Whether text is so large that things side by side need a line each.
bool journalLarge(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) > 20;

/// One line of text that shrinks instead of losing its end, such as the title
/// of a page in its AppBar.
class JournalFit extends StatelessWidget {
  const JournalFit(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(text, style: style),
  );
}

/// A title that wraps between words, never inside one. When its longest word
/// is wider than the screen less [inset], the whole title shrinks to fit it.
class JournalWords extends StatelessWidget {
  const JournalWords(this.text, {super.key, required this.inset, this.style});

  /// The room a dialog's margins and padding leave out in large text.
  static const dialog = 64.0;

  final String text;
  final double inset;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final drawn = DefaultTextStyle.of(context).style
        .merge(style)
        .copyWith(
          fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : null,
        );
    final scaler = MediaQuery.textScalerOf(context);
    final scale = (scaler.scale(14) / 14).clamp(1.0, 2.0);
    final dialogPaddingScale = 1 - (2 / 3) * (scale - 1);
    final room =
        MediaQuery.sizeOf(context).width -
        (inset == dialog
            ? (DialogTheme.of(context).insetPadding?.horizontal ?? 80) +
                  48 * dialogPaddingScale
            : inset);
    final size = drawn.fontSize!;
    final painter = TextPainter(
      text: TextSpan(text: text, style: drawn),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout();
    final word = painter.minIntrinsicWidth;
    painter.dispose();
    return Text(
      text,
      style: style,
      textScaler: word <= room
          ? scaler
          : TextScaler.linear(scaler.scale(size) / size * (room - 1) / word),
    );
  }
}

class JournalField extends StatelessWidget {
  const JournalField(
    this.label, {
    super.key,
    this.controller,
    this.error,
    this.hint,
    this.enabled = true,
    this.lines = 1,
    this.secret = false,
    this.keyboardType,
    this.onSubmitted,
  });
  final String label;
  final TextEditingController? controller;
  final String? error, hint;
  final bool enabled;

  /// The height in lines. A field of several lines grows with its text.
  final int lines;

  /// Masks a password or key and keeps it out of keyboard suggestions.
  final bool secret;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    minLines: lines,
    maxLines: lines == 1 ? 1 : null,
    obscureText: secret,
    autocorrect: !secret,
    enableSuggestions: !secret,
    keyboardType: keyboardType,
    onSubmitted: onSubmitted,
    decoration: JournalInput(
      labelText: label,
      hintText: hint,
      errorText: error,
      // An empty field of several lines starts with its label at the top.
      alignLabelWithHint: lines > 1,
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
          style: journalButton(context).copyWith(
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

/// Names a section of a scrolling page.
class JournalHeading extends StatelessWidget {
  const JournalHeading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Semantics(
      header: true,
      child: JournalWords(
        text,
        inset: 32,
        style: Theme.of(context).textTheme.titleLarge!
            .copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    ),
  );
}

BoxDecoration _topRule(BuildContext context) => BoxDecoration(
  border: Border(
    top: BorderSide(
      color: JournalRoles.of(context).divider.withValues(alpha: .4),
    ),
  ),
);

/// A labeled value. Unlike [JournalEntry] it opens nothing.
class JournalFact extends StatelessWidget {
  const JournalFact(
    this.title,
    this.detail, {
    super.key,
    this.icon,
    this.color,
    this.value,
    this.trailing,
  });
  final String title, detail;

  /// Marks a state named by [detail], in [color].
  final IconData? icon;
  final Color? color;

  /// A reading, such as a weight. A screen reader says it after the detail.
  final String? value;

  /// An action. Like [value], it moves below the title when it doesn't fit.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final quiet = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    final facts = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: text.bodyLarge!.copyWith(fontWeight: FontWeight.bold),
        ),
        Text.rich(
          TextSpan(
            children: [
              if (icon != null)
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: Icon(icon, size: 18, color: quiet),
                  ),
                ),
              TextSpan(text: detail, semanticsLabel: journalSpoken(detail)),
            ],
          ),
          style: text.bodyMedium!.copyWith(fontSize: 14, color: quiet),
        ),
      ],
    );
    final row = Container(
      decoration: _topRule(context),
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(vertical: 8),
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                if (value == null) MergeSemantics(child: facts) else facts,
                if (value case final value?)
                  Text(
                    value,
                    style: text.bodyLarge!.copyWith(
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ?trailing,
              ],
            ),
          ),
        ],
      ),
    );
    return value == null ? row : MergeSemantics(child: row);
  }
}

/// A record, result or group. Set [expanded] when it shows more in place
/// instead of opening another page.
class JournalEntry extends StatelessWidget {
  const JournalEntry(
    this.title, {
    super.key,
    required this.onPressed,
    this.detail = '',
    this.titleLines,
    this.icon,
    this.badge,
    this.badgeLabel,
    this.expanded,
    this.inset = false,
  });
  final String title, detail;

  /// Shortens a long title to this many lines.
  final int? titleLines;
  final IconData? icon;

  /// A short result beside the title, and how a screen reader names it.
  final String? badge, badgeLabel;
  final bool? expanded;
  final bool inset;

  /// Null while the entry can't be opened.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final r = JournalRoles.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      margin: EdgeInsetsDirectional.only(start: inset ? 16 : 0),
      decoration: _topRule(context),
      child: MergeSemantics(
        child: Semantics(
          expanded: expanded,
          child: TextButton(
            onPressed: onPressed,
            style: journalButton(context).copyWith(
              minimumSize: const WidgetStatePropertyAll(Size(48, 64)),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(vertical: 8),
              ),
              foregroundColor: WidgetStatePropertyAll(r.ink),
              shape: const WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                ),
              ),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Container(
                    decoration: BoxDecoration(
                      color: r.accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: Icon(icon, size: 24, color: r.onAccent),
                  ),
                  const SizedBox(width: 16),
                ],
                Expanded(
                  // A badge that doesn't fit beside the title moves below it.
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: titleLines,
                            overflow: titleLines == null
                                ? null
                                : TextOverflow.ellipsis,
                            style: text.bodyLarge!.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (detail.isNotEmpty)
                            Text(
                              detail,
                              semanticsLabel: journalSpoken(detail),
                              style: text.bodyMedium!.copyWith(
                                fontSize: 14,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                      if (badge case final badge?)
                        Container(
                          decoration: BoxDecoration(
                            color: r.accent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 2,
                          ),
                          child: Text(
                            badge,
                            semanticsLabel: badgeLabel,
                            style: text.bodyMedium!.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: r.onAccent,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(switch (expanded) {
                  null => Icons.chevron_right,
                  true => Icons.expand_less,
                  false => Icons.expand_more,
                }, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// An entry that shows [child] below it while open.
class JournalDisclosure extends StatefulWidget {
  const JournalDisclosure(
    this.title, {
    super.key,
    required this.child,
    this.detail = '',
    this.badge,
    this.open = false,
  });
  final String title, detail;
  final String? badge;
  final Widget child;

  /// Whether it starts open.
  final bool open;

  @override
  State<JournalDisclosure> createState() => _JournalDisclosureState();
}

class _JournalDisclosureState extends State<JournalDisclosure>
    with AutomaticKeepAliveClientMixin {
  late bool open = widget.open;

  // Stay open after scrolling out of view.
  @override
  bool get wantKeepAlive => open;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        JournalEntry(
          widget.title,
          detail: widget.detail,
          badge: widget.badge,
          expanded: open,
          onPressed: () {
            setState(() => open = !open);
            updateKeepAlive();
          },
        ),
        if (open)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 16, bottom: 16),
            child: widget.child,
          ),
      ],
    );
  }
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

/// A bar for work under way. Screen readers hear [label] once.
class JournalProgress extends StatelessWidget {
  const JournalProgress(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    label: label,
    excludeSemantics: true,
    child: const LinearProgressIndicator(),
  );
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

/// An error below the fields of a dialog. It scrolls into sight each time the
/// action reports it, since the action stays in reach while the fields scroll.
class JournalDialogError extends StatefulWidget {
  const JournalDialogError(this.message, {super.key});
  final String message;

  @override
  State<JournalDialogError> createState() => _JournalDialogErrorState();
}

class _JournalDialogErrorState extends State<JournalDialogError> {
  @override
  void initState() {
    super.initState();
    reveal();
  }

  @override
  void didUpdateWidget(JournalDialogError old) {
    super.didUpdateWidget(old);
    reveal();
  }

  void reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    Scrollable.ensureVisible(
      context,
      alignment: 1,
      duration: journalDuration(context, const Duration(milliseconds: 200)),
    );
  });

  @override
  Widget build(BuildContext context) =>
      JournalNotice(JournalStatus.error, widget.message);
}

class JournalFooter extends StatelessWidget {
  const JournalFooter(
    this.label, {
    super.key,
    required this.onPressed,
    this.busy = false,
    this.notice,
    this.secondary,
    this.onSecondary,
    this.inScroll = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  /// The result of the action, shown right above it.
  final Widget? notice;

  /// A quieter way out below the action. It waits while [busy].
  final String? secondary;
  final VoidCallback? onSecondary;
  final bool inScroll;

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      top: false,
      minimum: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notice case final notice?) ...[
            notice,
            const SizedBox(height: 12),
          ],
          Semantics(
            liveRegion: busy,
            child: FilledButton(
              style: journalButton(context).copyWith(
                foregroundColor: busy || onPressed == null
                    ? WidgetStatePropertyAll(JournalRoles.of(context).ink)
                    : null,
              ),
              onPressed: busy ? null : onPressed,
              child: Text(
                busy ? 'Busy · $label' : label,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          if (secondary case final secondary?) ...[
            const SizedBox(height: 4),
            TextButton(
              style: journalButton(context),
              onPressed: busy ? null : onSecondary,
              child: Text(secondary, textAlign: TextAlign.center),
            ),
          ],
        ],
      ),
    );
    return inScroll
        ? content
        : Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(primary: false, child: content),
          );
  }
}

Future<bool?> showJournalConfirmation(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool useRootNavigator = true,
}) => showJournalChoice<bool>(
  context,
  useRootNavigator: useRootNavigator,
  title: title,
  message: message,
  focusFirst: true,
  choices: [('Cancel', false), (action, true)],
);

/// Shows a dialog without its animation when the system's are off. It takes the
/// theme of the page, not that of the header or row that opened it.
Future<T?> showJournalDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool useRootNavigator = true,
}) => showDialog<T>(
  context: Navigator.of(context, rootNavigator: useRootNavigator).context,
  useRootNavigator: useRootNavigator,
  animationStyle: journalAnimation(context),
  builder: builder,
);

/// Asks for one of [choices]. With more than one, the last is the filled
/// action. Dismissing the dialog returns null.
Future<T?> showJournalChoice<T>(
  BuildContext context, {
  required String title,
  required String message,
  required List<(String, T?)> choices,
  bool focusFirst = false,
  bool useRootNavigator = true,
}) => showJournalDialog<T>(
  context,
  useRootNavigator: useRootNavigator,
  builder: (context) => AlertDialog(
    scrollable: true,
    actionsOverflowButtonSpacing: 8,
    title: JournalWords(title, inset: JournalWords.dialog),
    content: Text(message),
    actions: [
      for (final (index, (label, value)) in choices.indexed)
        if (index > 0 && index == choices.length - 1)
          FilledButton(
            style: journalButton(context),
            onPressed: () => Navigator.pop(context, value),
            child: Text(label),
          )
        else
          TextButton(
            autofocus: focusFirst && index == 0,
            style: journalButton(context),
            onPressed: () => Navigator.pop(context, value),
            child: Text(label),
          ),
    ],
  ),
);

Future<T?> showJournalSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  // The theme of the page, as in showJournalDialog.
  context: Navigator.of(context).context,
  sheetAnimationStyle: journalAnimation(context),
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
            child: JournalWords(
              title,
              inset: 32,
              style: Theme.of(context).textTheme.titleLarge,
            ),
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
              style: journalButton(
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

void _replaceJournalFeedback(
  ScaffoldMessengerState messenger,
  SnackBar snackBar,
  AnimationStyle? animation,
) {
  messenger.clearSnackBars();
  messenger.removeCurrentSnackBar();
  messenger.showSnackBar(snackBar, snackBarAnimationStyle: animation);
}

void showJournalFeedback(BuildContext context, String message) =>
    _replaceJournalFeedback(
      ScaffoldMessenger.of(context),
      SnackBar(content: Text(message)),
      journalMessageAnimation(context),
    );

/// Reports that [action] failed, until the user closes the message. Take it
/// before starting the work, so that it still shows after its page closes.
void Function(Object error) journalFailure(
  BuildContext context,
  String action,
) {
  final messenger = ScaffoldMessenger.of(context);
  final style = journalMessageAnimation(context);
  return (error) => _replaceJournalFeedback(
    messenger,
    SnackBar(
      content: Text(failureText(action, error)),
      duration: const Duration(days: 1),
      showCloseIcon: true,
    ),
    style,
  );
}
