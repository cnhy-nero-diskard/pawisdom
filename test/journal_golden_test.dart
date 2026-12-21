@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/journal_components.dart';

import 'journal_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadJournalFonts);
  for (final brightness in Brightness.values) {
    for (final narrow in [false, true]) {
      final variant = '${brightness.name}${narrow ? '-320-at-200' : ''}';
      testWidgets('journal components $variant', (t) async {
        final context = await gallery(t, brightness, narrow: narrow);
        Future<void> capture(String name) async {
          await t.pumpAndSettle();
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/journal/$variant-$name.png'),
          );
        }

        await capture('gallery');
        confirm(context);
        await capture('dialog');
        Navigator.pop(t.element(find.byType(AlertDialog)));
        await t.pumpAndSettle();
        sheet(context);
        await capture('sheet');
        Navigator.pop(t.element(find.text('Choose a station')));
        await t.pumpAndSettle();
        showJournalFeedback(context, 'Workout finished');
        await capture('feedback');
      });
    }
  }
}
