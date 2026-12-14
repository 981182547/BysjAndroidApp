import 'package:flutter/material.dart';

/// 暗色工业监控主题（参考越野射灯深色视觉体系，适配高铁货运监测）
class AppColors {
  static const bg = Color(0xFF0A0C10);
  static const surface = Color(0xFF15181F);
  static const surfaceHi = Color(0xFF1E222B);
  static const border = Color(0xFF2A2F3A);

  static const primary = Color(0xFF3B82F6);   // 高铁蓝
  static const online = Color(0xFF34D399);    // 在线绿
  static const warn = Color(0xFFF59E0B);      // 警示琥珀
  static const danger = Color(0xFFFF3B30);    // 报警红
  static const offline = Color(0xFF6B7280);

  static const textHi = Color(0xFFF3F5F9);
  static const textLo = Color(0xFF8A93A5);
}

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.primary,
    secondary: AppColors.online,
    error: AppColors.danger,
    surface: AppColors.surface,
    onSurface: AppColors.textHi,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppColors.textHi,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      iconTheme: IconThemeData(color: AppColors.textHi),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.primary.withValues(alpha: 0.22),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? AppColors.textHi : AppColors.textLo,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? AppColors.primary : AppColors.textLo,
        );
      }),
    ),
    dividerColor: AppColors.border,
    sliderTheme: const SliderThemeData(
      activeTrackColor: AppColors.primary,
      inactiveTrackColor: AppColors.border,
      thumbColor: Colors.white,
      trackHeight: 4,
    ),
  );
}
