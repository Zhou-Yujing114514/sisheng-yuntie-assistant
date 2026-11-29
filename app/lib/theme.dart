import 'package:flutter/material.dart';

/// 蓝白主题：在三月七助手粉白风格基础上改为蓝白。
/// 设计原则：清爽、高对比、适合横屏平板长时间挂机查看。
///
/// 兼容性：只使用 Flutter 3.0 ~ 3.24 均存在的 API（titleLarge/bodyLarge、
/// ButtonStyle + MaterialStateProperty.all），不使用已被移除的 headline6/bodyText1。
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

  /// 页面小标题样式（替代旧版 headline6，跨版本通用）
  static const TextStyle title = TextStyle(
    color: textMain, fontSize: 20, fontWeight: FontWeight.w600,
  );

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
      // 不用 cardTheme：3.24 起类型改为 CardThemeData，跨版本不兼容。
      // 各页面 Card 已用默认圆角，视觉影响可忽略。
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: MaterialStateProperty.all<Color>(primary),
          foregroundColor: MaterialStateProperty.all<Color>(Colors.white),
          shape: MaterialStateProperty.all<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          padding: MaterialStateProperty.all<EdgeInsetsGeometry>(
            const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          ),
        ),
      ),
      textTheme: const TextTheme(
        titleLarge: TextStyle(color: textMain, fontWeight: FontWeight.bold, fontSize: 22),
        bodyLarge: TextStyle(color: textMain, fontSize: 15),
        bodyMedium: TextStyle(color: textSub, fontSize: 13),
      ),
      dividerColor: const Color(0xFFE3EAF7),
    );
  }
}
