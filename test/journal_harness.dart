import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/journal_theme.dart';

Future<void> loadJournalFonts() async {
  for (final name in ['Inter', 'Lora', 'MaterialIcons']) {
    final path = name == 'MaterialIcons'
        ? 'fonts/MaterialIcons-Regular.otf'
        : 'assets/fonts/$name.ttf';
    await (FontLoader(name)..addFont(rootBundle.load(path))).load();
  }
}

Future<BuildContext> gallery(
  WidgetTester t,
  Brightness brightness, {
  bool narrow = false,
}) async {
  final now = DateTime.utc(2026, 12, 12);
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = narrow ? const Size(320, 1360) : const Size(400, 880);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: journalTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: TextScaler.linear(narrow ? 2 : 1),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const JournalHeader('Pawisdom'),
              JournalBanner('Offline', dismiss: () {}),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    const JournalMetric('32.5', 'kg'),
                    const JournalField('Note'),
                    JournalRow('Tower B', selected: true, onPressed: () {}),
                    const JournalRow('Tower C', onPressed: null),
                    JournalSourceRow(
                      'Last time',
                      '${now.day} Dec',
                      onPressed: () {},
                    ),
                    for (final status in JournalStatus.values)
                      JournalNotice(status, switch (status) {
                        JournalStatus.loading => 'History',
                        JournalStatus.empty => 'Log a set',
                        JournalStatus.success => 'Saved',
                        JournalStatus.error => 'Sync failed',
                        JournalStatus.warning => 'Alerts off',
                      }),
                    JournalFooter('Save', busy: true, onPressed: () {}),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: JournalFooter('Save changes', onPressed: () {}),
      ),
    ),
  );
  await t.runAsync(
    () => precacheImage(
      const AssetImage('assets/icon/pawisdom_foreground_1024.png'),
      t.element(find.byType(JournalHeader)),
    ),
  );
  await t.pumpAndSettle();
  return t.element(find.byType(JournalHeader));
}

Future<bool?> confirm(BuildContext context) => showJournalConfirmation(
  context,
  title: 'Save routine?',
  message: 'Keep these exercises?',
  action: 'Save',
);

Future<void> sheet(BuildContext context) => showJournalSheet<void>(
  context,
  title: 'Choose a station',
  builder: (context) => JournalRow(
    'Tower B',
    selected: true,
    onPressed: () => Navigator.pop(context),
  ),
);
