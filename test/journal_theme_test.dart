import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/main.dart' show WorkoutJournal;

void main() {
  test('journal foregrounds contrast against their intended surfaces', () {
    void check(Color a, Color b, [double minimum = 4.5]) {
      final values = [a.computeLuminance(), b.computeLuminance()]..sort();
      expect(
        (values.last + .05) / (values.first + .05),
        greaterThanOrEqualTo(minimum),
        reason: '$a on $b',
      );
    }

    for (final r in [JournalRoles.light, JournalRoles.dark]) {
      for (final ink in [r.ink, r.success, r.warning, r.error]) {
        check(ink, r.paper);
      }
      check(r.onHeader, r.header);
      check(r.onAccent, r.accent);
      check(r.divider, r.paper, 3);
      check(r.focus, r.paper, 3);
    }
  });

  testWidgets('system brightness switches the journal and bundled type', (
    t,
  ) async {
    final dispatcher = t.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await t.pumpWidget(const WorkoutJournal());
    BuildContext context() => t.element(find.byType(Navigator));
    expect(JournalRoles.of(context()).paper, JournalRoles.light.paper);
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await t.pump();
    expect(JournalRoles.of(context()).paper, JournalRoles.dark.paper);
    final type = Theme.of(context()).textTheme;
    expect(type.titleLarge!.fontFamily, 'Lora');
    expect(type.displayMedium!.fontFamily, 'Inter');
    expect(
      type.displayMedium!.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
    registerJournalFonts();
    final licensed = await t.runAsync(() async {
      final entries = await LicenseRegistry.licenses
          .where((entry) => entry.packages.any(['Lora', 'Inter'].contains))
          .take(2)
          .toList();
      return entries.expand((entry) => entry.packages).toSet();
    });
    expect(licensed, containsAll(['Lora', 'Inter']));
  });
}
