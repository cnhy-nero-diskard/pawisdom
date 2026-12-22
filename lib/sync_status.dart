import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Reports a save that stays unsynced.
///
/// Every keystroke is unsynced for a moment, so the status waits for [delay]
/// after the last [edit] and then stays until the save syncs.
class SyncStatus extends StatefulWidget {
  const SyncStatus({
    super.key,
    required this.pending,
    this.edit,
    this.delay = const Duration(seconds: 4),
    this.brief = false,
  });
  final bool pending;
  final Object? edit;
  final Duration delay;

  /// Shows the icon alone.
  final bool brief;

  @override
  State<SyncStatus> createState() => _SyncStatusState();
}

class _SyncStatusState extends State<SyncStatus> {
  Timer? timer;
  bool visible = false;

  @override
  void initState() {
    super.initState();
    if (widget.pending) wait();
  }

  @override
  void didUpdateWidget(SyncStatus old) {
    super.didUpdateWidget(old);
    if (!widget.pending) {
      timer?.cancel();
      visible = false;
    } else if (!visible && (!old.pending || old.edit != widget.edit)) {
      wait();
    }
  }

  void wait() {
    timer?.cancel();
    timer = Timer(widget.delay, () => setState(() => visible = true));
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      child: !visible
          ? const SizedBox.shrink()
          : Semantics(
              liveRegion: true,
              label: 'Saved on this device · waiting to sync',
              excludeSemantics: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Icon(Icons.cloud_off_outlined, size: 18, color: color),
                  // Large text leaves room for the labeled icon alone.
                  if (!widget.brief &&
                      MediaQuery.textScalerOf(context).scale(14) <= 18)
                    Text(
                      'Waiting to sync',
                      style: theme.textTheme.labelLarge!.copyWith(color: color),
                    ),
                ],
              ),
            ),
    );
  }
}
