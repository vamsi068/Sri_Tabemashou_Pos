import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class PosColors {
  static const sidebarDeep = Color(0xFF0E2C1F);
  static const sidebar = Color(0xFF143828);
  static const emerald = Color(0xFF173D2B);
  static const emeraldLight = Color(0xFF21523A);
  static const gold = Color(0xFFC8A054);
  static const goldLight = Color(0xFFE0C281);
  static const goldDark = Color(0xFF9F7A34);

  static const canvas = Color(0xFFFAF4EA);
  static const surface = Color(0xFFFFFDF9);
  static const surfaceWarm = Color(0xFFF6EFE2);
  static const border = Color(0xFFE5D9C3);
  static const borderLight = Color(0xFFEEE5D5);

  static const ink = Color(0xFF1A251F);
  static const body = Color(0xFF4F5A52);
  static const muted = Color(0xFF818B83);

  static const successBg = Color(0xFFE3F2E7);
  static const successText = Color(0xFF1E6E3E);
  static const warningBg = Color(0xFFFCF1D6);
  static const warningText = Color(0xFF9A6A16);
  static const dangerBg = Color(0xFFFBE4E2);
  static const dangerText = Color(0xFFB3322B);
  static const infoBg = Color(0xFFE4EFF6);
  static const infoText = Color(0xFF1E5D84);
}

abstract final class PosText {
  static TextStyle display(
    double size, {
    Color color = PosColors.emerald,
    FontWeight weight = FontWeight.w500,
    double height = 1.1,
  }) =>
      GoogleFonts.playfairDisplay(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
      );

  static TextStyle body(
    double size, {
    Color color = PosColors.body,
    FontWeight weight = FontWeight.w400,
    double height = 1.45,
    double? letterSpacing,
  }) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
}
