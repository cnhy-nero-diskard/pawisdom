@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'journal_harness.dart';
import 'surfaces.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadJournalFonts);

  for (final mode in Brightness.values) {
    for (final MapEntry(key: name, value: open) in surfaces.entries) {
      testWidgets('$name ${mode.name}', (t) async {
        final stage = Stage(t, mode);
        await open(stage);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            'goldens/journal/$name-${mode.name}-320-at-200.png',
          ),
        );
        await stage.close();
      });
    }
  }
}
