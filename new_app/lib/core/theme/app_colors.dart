import 'package:flutter/material.dart';

/// Official palette from the Figma style guide
/// (design_reference/style_guide/colors.png).
abstract final class AppColors {
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF1F1F20);

  // Neutral
  static const neutral100 = Color(0xFFF5F6F6); // frame background
  static const neutral200 = Color(0xFFE7ECEC); // decorative stroke
  static const neutral300 = Color(0xFFDADCDC);
  static const neutral400 = Color(0xFF8E9396); // input borders, hints
  static const neutral500 = Color(0xFF666A6B); // secondary text

  // Primary
  static const primary50 = Color(0xFFEAEEFA);
  static const primary100 = Color(0xFFCED6F4);
  static const primary200 = Color(0xFFA0AEEB);
  static const primary300 = Color(0xFF697ACD);
  static const primary400 = Color(0xFF3D4DA1);
  static const primary500 = Color(0xFF0E1E6D); // main action colour
  static const primary600 = Color(0xFF202A56); // brand primary

  /// Top of the header gradient seen on every screen.
  static const headerTop = Color(0xFF081345);

  // Accent (icon + container pairs only, never for text)
  static const accent500 = Color(0xFF36CED9);
  static const jadeContainer = Color(0xFFE3FDFF);
  static const jadeBody = Color(0xFF1E9898);
  static const greenContainer = Color(0xFFE3FFE9);
  static const greenBody = Color(0xFF3BC051);
  static const pinkContainer = Color(0xFFFFF1FD);
  static const pinkBody = Color(0xFFC772BB);

  // Success
  static const success100 = Color(0xFFDCFCE7);
  static const success500 = Color(0xFF22C55E);

  // Warning
  static const warning100 = Color(0xFFFFFBEB);
  static const warning500 = Color(0xFFFBBF24);

  // Error
  static const error100 = Color(0xFFFEE5E5);
  static const error500 = Color(0xFFDA2323);
  static const error600 = Color(0xFFAA0404);

  /// Top bar colour when a supervisor is viewing someone else's class.
  static const viewMode = Color(0xFF222222);
}
