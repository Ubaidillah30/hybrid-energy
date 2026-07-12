import 'package:flutter/material.dart';

/// Palet warna modern & minimal:
/// - SATU warna aksen utama (dipakai konsisten di seluruh app untuk
///   tombol, switch aktif, tab aktif, dsb) -- bukan warna berbeda-beda
///   tiap section seperti sebelumnya.
/// - Warna status (hijau/merah/kuning) tetap ada tapi HANYA dipakai untuk
///   makna status (ON/OFF/Peringatan), bukan tema warna section.
class AppPalette {
  final Color background;
  final Color surface; // kartu / card
  final Color surfaceAlt; // input box, chip belum aktif, dll
  final Color border;
  final Color accent; // satu warna aksen utama
  final Color accentSoft; // versi lembut dari accent (background badge/icon)
  final Color success;
  final Color danger;
  final Color warning;
  final Color textPrimary;
  final Color textSecondary;

  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.accent,
    required this.accentSoft,
    required this.success,
    required this.danger,
    required this.warning,
    required this.textPrimary,
    required this.textSecondary,
  });
}

class AppColors {
  AppColors._();

  static const AppPalette dark = AppPalette(
    background: Color(0xFF0F1115),
    surface: Color(0xFF181B21),
    surfaceAlt: Color(0xFF20242C),
    border: Color(0xFF2A2F38),
    accent: Color(0xFF3DDC97),
    accentSoft: Color(0x293DDC97),
    success: Color(0xFF3DDC97),
    danger: Color(0xFFF16565),
    warning: Color(0xFFF5A623),
    textPrimary: Color(0xFFEDEFF2),
    textSecondary: Color(0xFF8B92A0),
  );

  static const AppPalette light = AppPalette(
    background: Color(0xFFF5F6F8),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF0F1F4),
    border: Color(0xFFE3E5EA),
    accent: Color(0xFF0EA472),
    accentSoft: Color(0x220EA472),
    success: Color(0xFF0EA472),
    danger: Color(0xFFDC3545),
    warning: Color(0xFFC77700),
    textPrimary: Color(0xFF14161A),
    textSecondary: Color(0xFF676E7A),
  );

  static AppPalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme => _themeFrom(AppColors.dark, Brightness.dark);
  static ThemeData get lightTheme => _themeFrom(AppColors.light, Brightness.light);

  static ThemeData _themeFrom(AppPalette p, Brightness brightness) {
    return ThemeData(
      brightness: brightness,
      scaffoldBackgroundColor: p.background,
      fontFamily: 'Roboto',
      colorScheme: brightness == Brightness.dark
          ? ColorScheme.dark(primary: p.accent, secondary: p.accent, surface: p.surface)
          : ColorScheme.light(primary: p.accent, secondary: p.accent, surface: p.surface),
      textTheme: TextTheme(bodyMedium: TextStyle(color: p.textPrimary)),
      dividerColor: p.border,
    );
  }
}