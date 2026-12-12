import 'package:flutter/material.dart';

/// Design tokens matching `index.css` from the React marketplace UI.
abstract final class AppColors {
  static const Color bg = Color(0xFF0A0E0B);
  static const Color ink = Color(0xFF101510);
  static const Color surface = Color(0xFF1A211B);
  static const Color raised = Color(0xFF222B23);
  static const Color line = Color(0x14FFFFFF); // rgba(255,255,255,0.08)
  static const Color lineStrong = Color(0x26FFFFFF);
  static const Color lime = Color(0xFFB8F36B);
  static const Color forest = Color(0xFF1D382B);
  static const Color muted = Color(0xFF8C9A8E);
  static const Color fg = Color(0xFFF5F7F3);
  static const Color ok = Color(0xFF4CAF75);
  static const Color warn = Color(0xFFE9B949);
  static const Color bad = Color(0xFFE15B5B);
  static const Color sky = Color(0xFF38BDF8);
  static const Color mapBg = Color(0xFF142019);
  static const Color mapRoad1 = Color(0xFF24342A);
  static const Color mapRoad2 = Color(0xFF203026);
}

abstract final class AppRadii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double pill = 999;
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
}
