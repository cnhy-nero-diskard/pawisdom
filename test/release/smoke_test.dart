@TestOn('mac-os || linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Test fixtures only: these values follow Firebase's formats and belong to
// no real project.
final fixtureKey = 'AIza${'F' * 35}';
const fixtureAppId = '1:123456789012:android:0123456789abcdef';

/// Whether tool/check_apk.sh can find apksigner and aapt2 here.
bool get hasBuildTools {
  final home = Platform.environment['HOME'];
  final sdks = [
    Platform.environment['ANDROID_HOME'],
    Platform.environment['ANDROID_SDK_ROOT'],
    if (home != null) ...['$home/Library/Android/sdk', '$home/Android/Sdk'],
  ];
  for (final sdk in sdks.nonNulls) {
    final tools = Directory('$sdk/build-tools');
    if (tools.existsSync() &&
        tools.listSync().any(
          (dir) => File('${dir.path}/apksigner').existsSync(),
        )) {
      return true;
    }
  }
  return false;
}

void main() {
  late Directory temp;
  late String bin;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('smoke_public_apk');
    // Records any device access; the gate must stop before it.
    bin = '${temp.path}/bin';
    Directory(bin).createSync();
    final adb = File('$bin/adb')
      ..writeAsStringSync(
        '#!/bin/sh\necho "adb \$*" >> "${temp.path}/adb-calls"\nexit 1\n',
      );
    Process.runSync('chmod', ['+x', adb.path]);
  });
  tearDown(() => temp.deleteSync(recursive: true));

  /// An archive shaped like a personal build: it carries Firebase client
  /// configuration among its entries.
  String personalApk(String name) {
    final path = '${temp.path}/$name';
    final result = Process.runSync('python3', [
      '-I',
      '-c',
      '''
import json, sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w", zipfile.ZIP_DEFLATED) as apk:
    apk.writestr("AndroidManifest.xml", "not a binary manifest")
    apk.writestr("assets/flutter_assets/firebase.json",
                 json.dumps({"apiKey": sys.argv[2], "appId": sys.argv[3]}))
''',
      path,
      fixtureKey,
      fixtureAppId,
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return path;
  }

  Future<ProcessResult> smoke(
    String apk, [
    Map<String, String> environment = const {},
  ]) => Process.run(
    'bash',
    ['tool/smoke_public_apk.sh', apk],
    environment: {
      'PATH': '$bin:${Platform.environment['PATH']}',
      ...environment,
    },
  );

  test(
    'a personal artifact fails the public gate before any device is used',
    () async {
      final result = await smoke(personalApk('pawisdom-0.2.0+6-public.apk'));
      expect(result.exitCode, 1, reason: '${result.stdout}${result.stderr}');
      expect(
        result.stdout,
        contains(
          'FAIL  Google API key pattern (AIza…) found in: '
          'assets/flutter_assets/firebase.json',
        ),
      );
      expect(
        result.stdout,
        contains(
          'FAIL  Firebase Android app ID pattern found in: '
          'assets/flutter_assets/firebase.json',
        ),
      );
      expect(result.stderr, contains('The public gate refused'));
      expect('${result.stdout}${result.stderr}', isNot(contains(fixtureKey)));
      expect(File('${temp.path}/adb-calls').existsSync(), isFalse);
    },
    skip: hasBuildTools ? false : 'needs Android build-tools',
  );

  test('refuses a file not named as a public release APK', () async {
    final result = await smoke(personalApk('pawisdom-0.2.0+6-personal.apk'));
    expect(result.exitCode, 1);
    expect(result.stderr, contains('is not named like a public release APK'));
    expect(result.stdout, isNot(contains('Public gate')));
    expect(File('${temp.path}/adb-calls').existsSync(), isFalse);
  });

  test('needs an APK', () async {
    final result = await smoke('${temp.path}/missing.apk');
    expect(result.exitCode, 2);
    expect(result.stderr, contains('Usage: tool/smoke_public_apk.sh'));
  });

  group('on an emulator', () {
    final certificate = 'AB' * 32;
    late String apk;
    late File screenshot;

    void executable(String path, String text) {
      File(path)
        ..createSync(recursive: true)
        ..writeAsStringSync(text);
      Process.runSync('chmod', ['+x', path]);
    }

    setUp(() {
      // Stand-in build-tools that let the APK through the public gate.
      final tools = '${temp.path}/sdk/build-tools/99.0.0';
      executable('$tools/aapt2', '#!/bin/sh\necho dev.diskard.pawisdom\n');
      executable('$tools/apksigner', '''
#!/bin/sh
echo "Number of signers: 1"
echo "Signer #1 certificate DN: CN=Pawisdom"
echo "Signer #1 certificate SHA-256 digest: $certificate"
''');
      // An emulator showing setup. It records each call without "-s <serial>".
      executable('$bin/adb', r'''
#!/bin/sh
shift 2
echo "$*" >> "$ADB_CALLS"
case "$*" in
  "shell getprop ro.kernel.qemu") echo 1 ;;
  "exec-out cat /sdcard/ui.xml")
    echo '<node text="Connect Firebase" bounds="[0,0][9,9]">'
    echo '<node text="Choose google-services.json" bounds="[0,0][9,9]">' ;;
  "shell dumpsys window")
    echo "  mCurrentFocus=Window{1a2b u0 ${HUNG:+Application Not Responding: }$HUNG}" ;;
  "shell pidof dev.diskard.pawisdom") echo 42 ;;
  "shell dumpsys package dev.diskard.pawisdom") echo "versionCode=$INSTALLED" ;;
  "shell -T screencap -p") [ -n "$SCREEN" ] && printf %s "$SCREEN" ;;
esac
''');
      apk = '${temp.path}/pawisdom-0.2.0+6-public.apk';
      screenshot = File('${temp.path}/pawisdom-0.2.0+6-public-failure.png');
      final zip = Process.runSync('python3', [
        '-I',
        '-c',
        'import sys, zipfile\n'
            'with zipfile.ZipFile(sys.argv[1], "w") as apk:\n'
            '    apk.writestr("classes.dex", "plain")',
        apk,
      ]);
      expect(zip.exitCode, 0, reason: '${zip.stderr}');
    });

    Future<ProcessResult> start({
      int installed = 6,
      String screen = 'the screen',
      String hung = '',
    }) => smoke(apk, {
      'ANDROID_HOME': '${temp.path}/sdk',
      'ANDROID_SERIAL': 'emulator-5554',
      'PAWISDOM_RELEASE_CERT': certificate,
      'ADB_CALLS': '${temp.path}/adb-calls',
      'INSTALLED': '$installed',
      'SCREEN': screen,
      'HUNG': hung,
    });
    List<String> calls() => File('${temp.path}/adb-calls').readAsLinesSync();

    test('a failed check saves a screenshot before uninstalling', () async {
      final result = await start(installed: 7);
      expect(result.exitCode, 1, reason: '${result.stdout}${result.stderr}');
      expect(
        result.stdout,
        contains("FAIL  Android reports version code '7', expected 6"),
      );
      expect(result.stdout, contains('/pawisdom-0.2.0+6-public-failure.png\n'));
      expect(screenshot.readAsStringSync(), 'the screen');
      expect(calls().sublist(calls().length - 2), [
        'shell -T screencap -p',
        'uninstall dev.diskard.pawisdom',
      ]);
    });

    test("closes an app that isn't responding before Pawisdom opens", () async {
      const setup = 'com.google.android.googlesdksetup';
      final result = await start(hung: setup);
      expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
      expect(result.stdout, contains('closed $setup'));
      expect(
        calls(),
        containsAllInOrder([
          'shell am force-stop $setup',
          startsWith('shell am start -n dev.diskard.pawisdom/'),
        ]),
      );
    });

    test('passing checks save no screenshot', () async {
      final result = await start();
      expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
      expect(result.stdout, contains('Smoke checks passed'));
      expect(screenshot.existsSync(), isFalse);
      expect(calls().join('\n'), isNot(contains('force-stop')));
    });

    test('a failed check still fails when there is no screenshot', () async {
      final result = await start(installed: 7, screen: '');
      expect(result.exitCode, 1, reason: '${result.stdout}${result.stderr}');
      expect(result.stdout, contains('the device gave no screenshot'));
      expect(screenshot.existsSync(), isFalse);
    });
  });
}
