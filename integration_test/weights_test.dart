import 'package:firebase_auth/firebase_auth.dart';
import 'package:pawisdom/connection/services.dart';
import 'package:pawisdom/journal_store.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/weights.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'wait_for_text.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('overlapping CSV previews save only new valid readings', (
    t,
  ) async {
    await connectEmulators();
    await FirebaseAuth.instance.signOut();
    final user = (await FirebaseAuth.instance.signInAnonymously()).user!;
    final store = JournalStore(user.uid);
    Future<void> import(String data, int expected) async {
      await t.pumpWidget(
        MaterialApp(
          theme: journalTheme(Brightness.light),
          home: WeightImport(key: UniqueKey(), store: store),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, data);
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      await t.tap(find.text('Preview CSV'));
      await t.pumpAndSettle();
      final one = expected == 1;
      final save = 'Save $expected valid ${one ? 'reading' : 'readings'}';
      await waitForText(t, save);
      await t.tap(find.text(save).hitTestable());
      await t.pumpAndSettle();
      await waitForText(
        t,
        'Success · Saved $expected new ${one ? 'weigh-in' : 'weigh-ins'}.',
      );
    }

    await import(
      'Date,Weight,Unit\n2026-01-01,70,kg\n2026-01-02,154.3,lb\n2026-01-03,71,\n2026-01-04,invalid,kg',
      2,
    );
    await import('Date,Weight,Unit\n2026-01-01,70,kg\n2026-01-05,69,kg', 1);
    final saved = await store.sessions.where('kind', isEqualTo: 'weight').get();
    expect(saved.size, 3);
    expect(saved.docs.where((r) => r.data()['unit'] == 'lb').length, 1);
  });
}
