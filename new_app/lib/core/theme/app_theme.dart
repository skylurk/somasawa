import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';

abstract final class AppTheme {
  static const double screenPadding = 16;
  static const double cardRadius = 12;
  static const double sheetRadius = 24;
  static const double fieldRadius = 4;

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: AppColors.primary500,
      onPrimary: AppColors.white,
      secondary: AppColors.accent500,
      onSecondary: AppColors.black,
      error: AppColors.error500,
      onError: AppColors.white,
      surface: AppColors.white,
      onSurface: AppColors.black,
      outline: AppColors.neutral400,
      outlineVariant: AppColors.neutral200,
    );

    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(fieldRadius),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.neutral100,
      fontFamily: 'Roboto',
      splashFactory: InkRipple.splashFactory,
      dividerTheme: const DividerThemeData(
        color: AppColors.neutral200,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary500,
          foregroundColor: AppColors.white,
          disabledBackgroundColor: AppColors.neutral300,
          disabledForegroundColor: AppColors.white,
          minimumSize: const Size.fromHeight(44),
          shape: const StadiumBorder(),
          textStyle: AppText.body(AppText.medium),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary500,
          minimumSize: const Size.fromHeight(44),
          shape: const StadiumBorder(),
          side: const BorderSide(color: AppColors.primary500),
          textStyle: AppText.body(AppText.medium),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary500,
          textStyle: AppText.small(AppText.medium),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.white,
        hintStyle: AppText.body().copyWith(color: AppColors.neutral400),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: border(AppColors.neutral400),
        enabledBorder: border(AppColors.neutral400),
        focusedBorder: border(AppColors.primary500, 2),
        errorBorder: border(AppColors.error500),
        focusedErrorBorder: border(AppColors.error500, 2),
        errorStyle: AppText.xSmall().copyWith(color: AppColors.error500),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.black,
        contentTextStyle: AppText.small().copyWith(color: AppColors.white),
      ),
    );
  }
}
