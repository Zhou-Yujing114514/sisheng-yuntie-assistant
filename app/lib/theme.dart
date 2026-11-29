import 'package:flutter/material.dart';

/// 蓝白主题：在三月七助手粉白风格基础上改为蓝白。
/// 设计原则：清爽、高对比、适合横屏平板长时间挂机查看。
class AppTheme {
  static const Color primary = Color(0xFF2F7CF6);
  static const Color primaryDark = Color(0xFF1B5ED7);
  static const Color primaryLight = Color(0xFFE8F1FF);
  static const Color accent = Color(0xFF5AC8FA);
  static const Color background = Color(0xFFF5F8FF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color textMain = Color(0xFF1A2340);
  static const Color textSub = Color(0xFF6B7694);
  static const Color danger = Color(0xFFE5484D);
  static const Color success = Color(0xFF2EA043);

  static ThemeData light() {
    return ThemeData(
      useMaterial3: false,
      primaryColor: primary,
      colorScheme: ColorScheme.fromSwatch(
        primarySwatch: MaterialColor(primary.value, const <int, Color>{
          50: Color(0xFFE8F1FF),
          100: Color(0xFFCEE0FF),
          200: Color(0xFF9FC2FF),
          300: Color(0xFF6BA0FF),
          400: Color(0xFF4A87FF),
          500: primary,
          600: primaryDark,
          700: Color(0xFF164FB8),
          800: Color(0xFF103F94),
          900: Color(0xFF0A2C6B),
        }),
        accentColor: accent,
        backgroundColor: background,
      ).copyWith(secondary: accent),
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardTheme(
        color: surface,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          primary: primary,
          onPrimary: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      textTheme: const TextTheme(
        headline4: TextStyle(color: textMain, fontWeight: FontWeight.bold),
        headline6: TextStyle(color: textMain, fontWeight: FontWeight.w600),
        bodyText1: TextStyle(color: textMain, fontSize: 15),
        bodyText2: TextStyle(color: textSub, fontSize: 13),
      ),
      dividerColor: const Color(0xFFE3EAF7),
    );
  }
}
