import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Text styles from the Figma style guide. Font is Roboto (Android default).
/// Names follow the Figma style names: Heading/H1..H7 and Paragraph/Large..XSmall.
abstract final class AppText {
  static TextStyle _s(
    double size,
    double lineHeight,
    FontWeight weight, {
    double letterSpacing = 0,
    Color color = AppColors.black,
  }) => TextStyle(
    fontFamily: 'Roboto',
    fontSize: size,
    height: lineHeight / size,
    fontWeight: weight,
    letterSpacing: letterSpacing,
    color: color,
  );

  static const regular = FontWeight.w400;
  static const medium = FontWeight.w500;
  static const bold = FontWeight.w700;

  static TextStyle h1([FontWeight w = medium]) =>
      _s(32, 40, w, letterSpacing: -0.64);
  static TextStyle h2([FontWeight w = medium]) =>
      _s(28, 36, w, letterSpacing: -0.56);
  static TextStyle h3([FontWeight w = medium]) => _s(24, 32, w);
  static TextStyle h4([FontWeight w = medium]) => _s(22, 28, w);
  static TextStyle h5([FontWeight w = medium]) => _s(20, 28, w);
  static TextStyle h6([FontWeight w = medium]) => _s(18, 24, w);
  static TextStyle h7([FontWeight w = medium]) => _s(16, 20, w);

  static TextStyle large([FontWeight w = regular]) => _s(18, 28, w);
  static TextStyle body([FontWeight w = regular]) => _s(16, 24, w);
  static TextStyle small([FontWeight w = regular]) => _s(14, 20, w);
  static TextStyle xSmall([FontWeight w = regular]) => _s(12, 20, w);

  /// Uppercase label such as the date beside "To do list".
  static TextStyle overline() =>
      _s(14, 20, medium, letterSpacing: 0.42, color: AppColors.neutral500);
}
