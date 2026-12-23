import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'connection/session.dart';
import 'history.dart';
import 'journal_components.dart';
import 'journal_store.dart';
import 'journal_theme.dart';
import 'rest_timer.dart';
import 'session_records.dart';
import 'updates/settings.dart';

enum Destination {
  today('Today', Icons.calendar_today_outlined),
  history('History', Icons.schedule),
  progress('Progress', Icons.bar_chart),
  profile('Profile', Icons.person_outline);

  const Destination(this.label, this.icon);
  final String label;
  final IconData icon;
}

class JournalShell extends StatefulWidget {
  const JournalShell({
    super.key,
    required this.today,
    this.profile = const SizedBox(),
    this.profileBuilder,
    required this.store,
    required this.records,
    required this.refresh,
  });
  final Widget today, profile;
  final Widget Function(bool selected)? profileBuilder;
  final JournalStore store;

  /// Starts a read of the account's records. Retry calls it again.
  final Stream<List<SessionRecord>> Function() records;
  final VoidCallback refresh;

  @override
  State<JournalShell> createState() => _JournalShellState();
}

class _JournalShellState extends State<JournalShell>
    with WidgetsBindingObserver {
  Destination page = Destination.today;
  late var records = widget.records();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool get visible => ModalRoute.of(context)?.isCurrent == true;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        page == Destination.history &&
        visible) {
      widget.refresh();
    }
  }

  void select(Destination next) {
    if (page == next) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => page = next);
    if (next == Destination.history) widget.refresh();
  }

  Widget tab(Destination destination) {
    final selected = page == destination;
    final roles = JournalRoles.of(context);
    final color = selected ? Theme.of(context).colorScheme.primary : roles.ink;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          key: ValueKey(destination.label),
          onTap: () => select(destination),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(destination.icon, color: color),
                const SizedBox(height: 4),
                // Four words share the width of a narrow phone, so they stop
                // growing at 125% and stay whole.
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.25,
                  child: Text(
                    destination.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: color,
                      fontWeight: selected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: 48,
                  height: 4,
                  color: selected ? color : Colors.transparent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = page == Destination.today;
    final body = SafeArea(
      bottom: false,
      child: Column(
        children: [
          if (!today) JournalHeader(page.label),
          const UpdatePresenter(),
          const TransferIndicator(),
          if (ConnectionScope.maybeOf(context) case ConnectionSession(
            :final String message,
            :final dismiss,
          ))
            JournalBanner(message, dismiss: dismiss),
          Expanded(
            child: StreamBuilder(
              stream: records,
              builder: (context, snapshot) => IndexedStack(
                index: page.index,
                children: [
                  // Reads the scope for Today alone. The other tabs need not
                  // rebuild whenever a dialog opens or closes.
                  Builder(
                    builder: (context) => RestAnnouncementScope(
                      visible:
                          today && RestAnnouncementScope.visibleOf(context),
                      child: ExcludeFocus(
                        excluding: !today,
                        child: widget.today,
                      ),
                    ),
                  ),
                  for (final progress in [false, true])
                    History(
                      store: widget.store,
                      snapshot: snapshot,
                      progress: progress,
                      onToday: () => select(Destination.today),
                      onRetry: () => setState(() => records = widget.records()),
                    ),
                  widget.profileBuilder?.call(page == Destination.profile) ??
                      widget.profile,
                ],
              ),
            ),
          ),
        ],
      ),
    );
    final navigation = SafeArea(
      top: false,
      maintainBottomViewPadding: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(height: 1),
          Row(children: Destination.values.map(tab).toList()),
        ],
      ),
    );
    // Without an AppBar, Android would keep the status icons of the page
    // before, which are light to suit its green header.
    final light = Theme.of(context).brightness == Brightness.light;
    final statusBar = SystemUiOverlayStyle(
      statusBarIconBrightness: light ? Brightness.dark : Brightness.light,
      statusBarBrightness: light ? Brightness.light : Brightness.dark,
    );
    // The builders below run on every frame of the keyboard's movement. The
    // body and navigation are built above so that those frames only lay out.
    return Builder(
      builder: (context) => Scaffold(
        // Behind a dialog or sheet, the page ignores that route's keyboard.
        resizeToAvoidBottomInset:
            (ModalRoute.isCurrentOf(context) ?? true) &&
            RestAnnouncementScope.visibleOf(context),
        body: AnnotatedRegion(value: statusBar, child: body),
        // The keyboard slides over the bar, so it is only hidden from
        // assistive technology and focus.
        bottomNavigationBar: Builder(
          builder: (context) {
            final covered = MediaQuery.viewInsetsOf(context).bottom > 0;
            return ExcludeSemantics(
              excluding: covered,
              child: ExcludeFocus(excluding: covered, child: navigation),
            );
          },
        ),
      ),
    );
  }
}
