import 'package:material_ui/material_ui.dart';

/// Whether the system asks for changes without animation.
bool journalStill(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

/// How long a custom transition takes, which is no time while [journalStill].
Duration journalDuration(BuildContext context, Duration duration) =>
    journalStill(context) ? Duration.zero : duration;

/// The style for a route, menu or message that takes one.
AnimationStyle? journalAnimation(BuildContext context) =>
    journalStill(context) ? AnimationStyle.noAnimation : null;

/// [journalAnimation] for a brief message. Leaving takes one frame, because
/// ScaffoldMessenger can't show a waiting message in the call that hides one.
AnimationStyle? journalMessageAnimation(BuildContext context) =>
    journalStill(context)
    ? const AnimationStyle(
        duration: Duration.zero,
        reverseDuration: Duration(microseconds: 1),
      )
    : null;

/// Opens pages and answers taps without animation while [journalStill].
///
/// Flutter only shortens its own animations then, which still leaves frames
/// between one page and the next.
class JournalMotion extends StatelessWidget {
  const JournalMotion({super.key, required this.child});
  final Widget child;

  // The theme always wraps the child, so changing the setting keeps its state.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: journalStill(context)
          ? theme.copyWith(
              splashFactory: NoSplash.splashFactory,
              pageTransitionsTheme: const PageTransitionsTheme(
                builders: {
                  TargetPlatform.android: _NoTransition(),
                  TargetPlatform.iOS: _NoTransition(),
                  TargetPlatform.macOS: _NoTransition(),
                  TargetPlatform.linux: _NoTransition(),
                  TargetPlatform.windows: _NoTransition(),
                  TargetPlatform.fuchsia: _NoTransition(),
                },
              ),
            )
          : theme,
      child: child,
    );
  }
}

class _NoTransition extends PageTransitionsBuilder {
  const _NoTransition();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
