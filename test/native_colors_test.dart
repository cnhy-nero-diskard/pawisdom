import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/journal_theme.dart';

void main() {
  for (final (mode, folder) in [
    (Brightness.light, 'values'),
    (Brightness.dark, 'values-night'),
  ]) {
    test('Android uses the ${mode.name} journal colours', () {
      final colors = File('android/app/src/main/res/$folder/colors.xml')
          .readAsStringSync();
      final roles = journalTheme(mode).extension<JournalRoles>()!;
      for (final (name, role) in [
        ('journal_paper', roles.paper),
        ('journal_ink', roles.ink),
      ]) {
        final hex = role.toARGB32().toRadixString(16).substring(2);
        expect(
          colors,
          contains('<color name="$name">#${hex.toUpperCase()}</color>'),
        );
      }
    });
  }
}
