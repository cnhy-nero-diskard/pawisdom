import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

void registerJournalFonts() {
  LicenseRegistry.addLicense(() async* {
    for (final family in ['Lora', 'Inter']) {
      final text = await rootBundle.loadString(
        'assets/fonts/${family.toLowerCase()}-OFL.txt',
      );
      yield LicenseEntryWithLineBreaks([family], text);
    }
  });
}

@immutable
class JournalRoles extends ThemeExtension<JournalRoles> {
  const JournalRoles({
    required this.paper,
    required this.ink,
    required this.header,
    required this.onHeader,
    required this.accent,
    required this.onAccent,
    required this.divider,
    required this.success,
    required this.warning,
    required this.error,
    required this.focus,
  });
  final Color paper;
  final Color ink;
  final Color header;
  final Color onHeader;
  final Color accent;
  final Color onAccent;
  final Color divider;
  final Color success;
  final Color warning;
  final Color error;
  final Color focus;

  static const light = JournalRoles(
    paper: Color(0xfff8f5ed),
    ink: Color(0xff172821),
    header: Color(0xff285c49),
    onHeader: Color(0xfff8f5ed),
    accent: Color(0xffc5f2d7),
    onAccent: Color(0xff143d2d),
    divider: Color(0xff617369),
    success: Color(0xff216243),
    warning: Color(0xff804500),
    error: Color(0xffa32229),
    focus: Color(0xff155d92),
  );
  static const dark = JournalRoles(
    paper: Color(0xff101b17),
    ink: Color(0xfff8f5ed),
    header: Color(0xff183e32),
    onHeader: Color(0xfff8f5ed),
    accent: Color(0xff94dcb4),
    onAccent: Color(0xff102e22),
    divider: Color(0xff93a69c),
    success: Color(0xff94dcb4),
    warning: Color(0xffffcb83),
    error: Color(0xffffb4ab),
    focus: Color(0xff91ccff),
  );
  static JournalRoles of(BuildContext context) =>
      Theme.of(context).extension<JournalRoles>()!;

  @override
  JournalRoles copyWith({
    Color? paper,
    Color? ink,
    Color? header,
    Color? onHeader,
    Color? accent,
    Color? onAccent,
    Color? divider,
    Color? success,
    Color? warning,
    Color? error,
    Color? focus,
  }) => JournalRoles(
    paper: paper ?? this.paper,
    ink: ink ?? this.ink,
    header: header ?? this.header,
    onHeader: onHeader ?? this.onHeader,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    divider: divider ?? this.divider,
    success: success ?? this.success,
    warning: warning ?? this.warning,
    error: error ?? this.error,
    focus: focus ?? this.focus,
  );

  @override
  JournalRoles lerp(JournalRoles? other, double t) {
    if (other == null) return this;
    return JournalRoles(
      paper: Color.lerp(paper, other.paper, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      header: Color.lerp(header, other.header, t)!,
      onHeader: Color.lerp(onHeader, other.onHeader, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      focus: Color.lerp(focus, other.focus, t)!,
    );
  }
}

ThemeData journalTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final r = dark ? JournalRoles.dark : JournalRoles.light;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: r.header,
        brightness: brightness,
      ).copyWith(
        surface: r.paper,
        onSurface: r.ink,
        primary: dark ? r.accent : r.header,
        onPrimary: dark ? r.onAccent : r.onHeader,
        primaryContainer: r.accent,
        onPrimaryContainer: r.onAccent,
        secondaryContainer: r.accent,
        onSecondaryContainer: r.onAccent,
        outline: r.divider,
        error: r.error,
        onError: r.paper,
        inverseSurface: r.ink,
        onInverseSurface: r.paper,
      );
  final theme = ThemeData(
    colorScheme: scheme,
    fontFamily: 'Inter',
    extensions: [r],
    scaffoldBackgroundColor: r.paper,
    dividerColor: r.divider,
    focusColor: r.focus.withValues(alpha: 0.16),
    appBarTheme: AppBarThemeData(
      backgroundColor: r.header,
      foregroundColor: r.onHeader,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: 'Lora',
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: r.onHeader,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: r.paper,
      // Leaves room for whole words in large text on a narrow screen.
      insetPadding: const EdgeInsets.all(24),
      titleTextStyle: TextStyle(
        fontFamily: 'Lora',
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: r.ink,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(color: r.paper),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: r.paper,
      modalBackgroundColor: r.paper,
    ),
    bannerTheme: MaterialBannerThemeData(
      backgroundColor: r.paper,
      contentTextStyle: TextStyle(
        color: r.ink,
        fontFamily: 'Inter',
        fontSize: 16,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: r.ink,
      contentTextStyle: TextStyle(
        color: r.paper,
        fontFamily: 'Inter',
        fontSize: 16,
      ),
    ),
  );
  final text = theme.textTheme.apply(bodyColor: r.ink, displayColor: r.ink);
  return theme.copyWith(
    textTheme: text.copyWith(
      bodyMedium: text.bodyMedium!.copyWith(fontSize: 16),
      titleLarge: text.titleLarge!.copyWith(
        fontFamily: 'Lora',
        fontSize: 22,
        fontWeight: FontWeight.w600,
      ),
      headlineLarge: text.headlineLarge!.copyWith(
        fontFamily: 'Lora',
        fontSize: 32,
        fontWeight: FontWeight.w600,
      ),
      displayMedium: text.displayMedium!.copyWith(
        fontSize: 48,
        fontWeight: FontWeight.bold,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}
