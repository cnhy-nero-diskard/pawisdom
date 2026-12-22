import 'dart:convert';
import 'dart:io' show ZLibEncoder;
import 'dart:typed_data';

import 'package:pawisdom/history_progress.dart';
import 'package:pawisdom/interpretation.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/weights.dart';
import 'package:flutter_test/flutter_test.dart';

import 'journal_harness.dart';
import 'records_harness.dart';

/// A ZIP archive with the given text files, deflated like a real workbook.
/// CRCs are left at zero because the reader does not check them.
List<int> zip(Map<String, String> files) {
  final out = BytesBuilder(), directory = BytesBuilder();
  Uint8List le(List<(int, int)> fields) {
    final b = ByteData(fields.fold(0, (n, f) => n + f.$2));
    var at = 0;
    for (final (value, size) in fields) {
      size == 2
          ? b.setUint16(at, value, Endian.little)
          : b.setUint32(at, value, Endian.little);
      at += size;
    }
    return b.buffer.asUint8List();
  }

  files.forEach((name, text) {
    final n = utf8.encode(name), raw = utf8.encode(text);
    final data = ZLibEncoder(raw: true).convert(raw);
    final offset = out.length;
    out
      ..add(le([(0x04034b50, 4), (20, 2), (0, 2), (8, 2), (0, 4), (0, 4)]))
      ..add(le([(data.length, 4), (raw.length, 4), (n.length, 2), (0, 2)]))
      ..add(n)
      ..add(data);
    directory
      ..add(le([(0x02014b50, 4), (20, 2), (20, 2), (0, 2), (8, 2), (0, 4)]))
      ..add(le([(0, 4), (data.length, 4), (raw.length, 4), (n.length, 2)]))
      ..add(le([(0, 2), (0, 2), (0, 2), (0, 2), (0, 4), (offset, 4)]))
      ..add(n);
  });
  final start = out.length, size = directory.length;
  out
    ..add(directory.takeBytes())
    ..add(le([(0x06054b50, 4), (0, 2), (0, 2), (files.length, 2)]))
    ..add(le([(files.length, 2), (size, 4), (start, 4), (0, 2)]));
  return out.takeBytes();
}

String cell(String ref, String text) =>
    '<c r="$ref" t="str"><v>${text.replaceAll('&', '&amp;')}</v></c>';

/// A workbook shaped like a real Arboleaf export: "Measure Time" first,
/// "Weight(kg)", other body composition columns, string cells, newest first.
List<int> arboleaf(List<(String, String, String)> readings) {
  final rows = [('Measure Time', 'Weight(kg)', 'Body Fat(%)'), ...readings];
  final sheet = StringBuffer(
    '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>',
  );
  for (final (i, (time, kg, fat)) in rows.indexed) {
    sheet.write(
      '<row r="${i + 1}">${cell('A${i + 1}', time)}${cell('B${i + 1}', kg)}'
      '${fat.isEmpty ? '' : cell('C${i + 1}', fat)}'
      '${cell('E${i + 1}', i == 0 ? 'Device Name & Model' : 'CS10E')}</row>',
    );
  }
  sheet.write('</sheetData></worksheet>');
  return zip({
    '[Content_Types].xml': '<Types/>',
    'xl/workbook.xml': '<workbook><sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/></sheets></workbook>',
    'xl/_rels/workbook.xml.rels': '<Relationships><Relationship Id="rId1" Target="worksheets/sheet1.xml"/></Relationships>',
    'xl/worksheets/sheet1.xml': sheet.toString(),
  });
}

void main() {
  test('CSV preserves text, quoted commas, escaped quotes and newlines', () {
    expect(csvRows('\uFEFF001,"a,b","two ""lines""\r\nhere"\r\n, ,'), [
      ['001', 'a,b', 'two "lines"\nhere'],
    ]);
  });

  test('CSV rejects broken quotes instead of consuming later rows', () {
    expect(() => csvRows('date,"70\nnext,71'), throwsFormatException);
    expect(() => csvRows('date,"70"kg'), throwsFormatException);
  });

  test('previews mapped rows, open units, invalid values and overlaps', () {
    final first = csvRows(
      'Date,Weight,Unit,Note\r\n2026-01-01,70,kg,"local, export"\r\n2026-01-02,154,lb,\r\n2026-01-03,71,,\r\n2026-01-04,no,kg,\r\n2026-02-30,70,kg,',
    );
    final preview = weightPreview(first, 0, 1, 2, -1, '', {});
    expect(preview.where((r) => r['problem'] == null).length, 2);
    expect(preview[2]['problem'], 'Review unit');
    expect(preview[3]['problem'], 'Invalid weight');
    expect(preview[4]['problem'], 'Review timestamp');
    final again = weightPreview(
      csvRows('Date,Weight (kg)\n2026-01-01,70.0\n2026-01-06,71'),
      0,
      1,
      -1,
      -1,
      'kg',
      {preview.first['id']},
    );
    expect(again.map((r) => r['duplicate']), [true, false]);
  });

  test('reads an Arboleaf XLSX export with its real headers', () {
    final bytes = arboleaf([
      ('12/13/2026 10:32:22', '99.55', '39.3'),
      ('12/09/2026 09:25:20', '99.5', '39.1'),
      ('10/11/2026 14:24:59', '102.1', ''),
    ]);
    expect(isXlsx(bytes), isTrue);
    final rows = exportRows(bytes);
    expect(rows.first, [
      'Measure Time',
      'Weight(kg)',
      'Body Fat(%)',
      '',
      'Device Name & Model',
    ]);
    expect(rows[3], ['10/11/2026 14:24:59', '102.1', '', '', 'CS10E']);

    final guess = guessWeightColumns(rows.first);
    expect(guess, (date: 0, time: -1, weight: 1, unit: -1, headerUnit: 'kg'));
    expect(hasYearLastDates(rows, 0), isTrue);
    expect(dayFirstDates(rows, 0), isFalse);

    final preview = weightPreview(rows, 0, 1, -1, -1, 'kg', {});
    expect(preview.map((r) => r['problem']), everyElement(isNull));
    expect(preview.first['date'].toDate(), DateTime(2026, 12, 13, 10, 32, 22));
    expect(preview[1]['date'].toDate(), DateTime(2026, 12, 9, 9, 25, 20));
    expect(preview.map((r) => r['weight']), [99.55, 99.5, 102.1]);
    expect(preview.map((r) => r['unit']), everyElement('kg'));
  });

  test('a later Arboleaf export adds only its new readings', () {
    List<Map<String, dynamic>> preview(List<int> bytes, Set<String> existing) =>
        weightPreview(exportRows(bytes), 0, 1, -1, -1, 'kg', existing);
    final earlier = preview(
      arboleaf([
        ('12/09/2026 09:25:20', '99.5', '39.1'),
        ('12/08/2026 10:08:59', '99.4', '39'),
      ]),
      {},
    );
    final later = preview(
      arboleaf([
        ('12/13/2026 10:32:22', '99.55', '39.3'),
        ('12/09/2026 09:25:20', '99.5', '39.1'),
        ('12/08/2026 10:08:59', '99.4', '39'),
        ('13/12/2026 10:32:22', '99.55', ''),
      ]),
      earlier.map((r) => r['id'] as String).toSet(),
    );
    expect(later.map((r) => r['duplicate']), [false, true, true, false]);
    expect(later.last['problem'], 'Review timestamp');
    expect(
      later.where((r) => r['problem'] == null && !r['duplicate']).length,
      1,
    );
  });

  test('day-first exports are detected and read when chosen', () {
    final rows = csvRows(
      'Measure Time,Weight(kg)\n13/12/2026 10:32,99\n01/12/2026 08:00,98',
    );
    expect(dayFirstDates(rows, 0), isTrue);
    final preview = weightPreview(rows, 0, 1, -1, -1, 'kg', {}, dayFirst: true);
    expect(preview[0]['date'].toDate(), DateTime(2026, 12, 13, 10, 32));
    expect(preview[1]['date'].toDate(), DateTime(2026, 12, 1, 8));
  });

  group('Progress', () {
    setUpAll(loadJournalFonts);
    Future<void> open(
      WidgetTester t,
      List<Json> weights, {
      bool narrow = false,
    }) => openShell(
      t,
      reads([...liftNotes(), ...weights]),
      tab: 'Progress',
      narrow: narrow,
    );

    testWidgets('without weigh-ins still shows lifting progress', (t) async {
      await open(t, [weighIn(70, null)]);
      expect(
        find.text('No entries · Import dated weigh-ins to see a trend.'),
        findsOne,
      );
      expect(find.byType(JournalMetric), findsNothing);
      expect(find.text('New load'), findsOne);
    });

    testWidgets('one weigh-in shows its value without a trend', (t) async {
      await open(t, [weighIn(70, day(20))]);
      expect(find.text('70 kg', findRichText: true), findsOne);
      expect(find.byType(WeightTrend), findsNothing);
      expect(find.text('1 weigh-in'), findsOne);
    });

    testWidgets('mixed units share a trend and keep their reported values', (
      t,
    ) async {
      await open(t, [
        weighIn(154.3, day(20), unit: 'lb'),
        weighIn(71.99, day(6)),
      ]);
      expect(find.text('69.99 kg', findRichText: true), findsOne);
      expect(find.text('Down 2 kg since Dec 6, 2026'), findsOne);
      await t.tap(find.text('2 weigh-ins'));
      await t.pumpAndSettle();
      expect(find.text('154.3 lb'), findsOne);
      expect(find.text('Dec 20, 2026 · 69.99 kg'), findsOne);
      expect(find.text('71.99 kg'), findsOne);
      expect(find.text('Dec 6, 2026'), findsOne);
    });

    testWidgets('many weigh-ins stay behind lifting progress until opened', (
      t,
    ) async {
      await open(t, manyWeighIns(300));
      final lifting = find.text('Lifting progress').hitTestable();
      expect(lifting, findsOne);
      expect(find.text('+1 rep').hitTestable(), findsOne);
      expect(find.byType(JournalEntry), findsNWidgets(3));
      await t.tap(find.text('300 weigh-ins'));
      await t.pumpAndSettle();
      expect(find.text('72.72 kg'), findsOne);
      expect(find.byType(JournalEntry).evaluate().length, lessThan(30));
    });

    testWidgets('fits a narrow screen with large text', (t) async {
      await open(t, manyWeighIns(300), narrow: true);
      expect(t.takeException(), isNull);
    });
  });
}
