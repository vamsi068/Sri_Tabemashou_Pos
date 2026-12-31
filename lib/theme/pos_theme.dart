import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class PosColors {
  // Unified Japanese Washi Cream + Deep Forest Pine-Teal POS Theme
  static const sidebarDeep = Color(0xFF053C39);
  static const sidebar = Color(0xFF074E4A);
  static const emerald = Color(0xFF0B746B);
  static const emeraldLight = Color(0xFF148E84);
  static const tealSoft = Color(0xFFE5F3F1);
  static const tealBorder = Color(0xFFBCDAD5);

  // Brushed Antique Gold & Sakura accents
  static const gold = Color(0xFFC99B44);
  static const goldLight = Color(0xFFEDD496);
  static const goldDark = Color(0xFF9C7224);
  static const sakuraBg = Color(0xFFFDECE9);
  static const sakuraAccent = Color(0xFFE8938B);
  static const activePillCream = Color(0xFFFDF3E1);

  // Warm Washi Paper Canvas & Crisp Ivory Cards
  static const canvas = Color(0xFFFAF3E8);
  static const surface = Color(0xFFFFFDF9);
  static const surfaceWarm = Color(0xFFF7EFE2);
  static const border = Color(0xFFEAE0D2);
  static const borderLight = Color(0xFFF2EAE0);

  // Sumi Ink Typography
  static const ink = Color(0xFF172B2A);
  static const body = Color(0xFF4B605F);
  static const muted = Color(0xFF7D908E);

  // Semantic Status Tokens
  static const successBg = Color(0xFFE3F5ED);
  static const successText = Color(0xFF12805C);
  static const warningBg = Color(0xFFFEF3DC);
  static const warningText = Color(0xFFC47B15);
  static const dangerBg = Color(0xFFFDE9E6);
  static const dangerText = Color(0xFFD6453A);
  static const infoBg = Color(0xFFE5F1F8);
  static const infoText = Color(0xFF196791);
  static const neutralBg = Color(0xFFF2ECE3);
  static const neutralText = Color(0xFF5D6D6C);
}

abstract final class PosText {
  static TextStyle display(
    double size, {
    Color color = PosColors.ink,
    FontWeight weight = FontWeight.w600,
    double height = 1.18,
  }) =>
      GoogleFonts.lora(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: size >= 24 ? -0.35 : -0.15,
      );

  static TextStyle body(
    double size, {
    Color color = PosColors.body,
    FontWeight weight = FontWeight.w400,
    double height = 1.4,
    double? letterSpacing,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
}
