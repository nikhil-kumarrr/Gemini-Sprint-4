import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class FraudShieldTheme {
  FraudShieldTheme._();

  // Brand palette aligned with FraudShield AI deck & financial trust aesthetic
  static const Color primaryIndigo = Color(0xFF3B5BDB);
  static const Color deepNavy = Color(0xFF0F172A);
  static const Color slateText = Color(0xFF334155);
  static const Color mutedSlate = Color(0xFF64748B);
  static const Color softSurface = Color(0xFFF8FAFC);
  static const Color cardBorder = Color(0xFFE2E8F0);
  static const Color aiLavenderSurface = Color(0xFFEEF2FF);

  // Semantic Risk Colors
  static const Color highRiskRed = Color(0xFFDC2626);
  static const Color highRiskBg = Color(0xFFFEF2F2);
  static const Color suspiciousAmber = Color(0xFFD97706);
  static const Color suspiciousBg = Color(0xFFFFFBEB);
  static const Color lowRiskGreen = Color(0xFF059669);
  static const Color lowRiskBg = Color(0xFFECFDF5);
  static const Color inconclusiveGray = Color(0xFF475569);
  static const Color inconclusiveBg = Color(0xFFF1F5F9);

  static Color riskColor(String level) {
    switch (level.toUpperCase()) {
      case 'HIGH':
        return highRiskRed;
      case 'SUSPICIOUS':
      case 'MEDIUM':
        return suspiciousAmber;
      case 'LOW':
        return lowRiskGreen;
      default:
        return inconclusiveGray;
    }
  }

  static Color riskBackground(String level, bool isDark) {
    if (isDark) {
      return riskColor(level).withValues(alpha: 0.18);
    }
    switch (level.toUpperCase()) {
      case 'HIGH':
        return highRiskBg;
      case 'SUSPICIOUS':
      case 'MEDIUM':
        return suspiciousBg;
      case 'LOW':
        return lowRiskBg;
      default:
        return inconclusiveBg;
    }
  }

  static ThemeData lightTheme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryIndigo,
        primary: primaryIndigo,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: softSurface,
      fontFamily: GoogleFonts.inter().fontFamily,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: deepNavy,
        displayColor: deepNavy,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: deepNavy,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: cardBorder),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primaryIndigo, width: 1.8),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryIndigo,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
    );
  }

  static ThemeData darkTheme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF6366F1),
        brightness: Brightness.dark,
        surface: const Color(0xFF1E293B),
      ),
      scaffoldBackgroundColor: const Color(0xFF0B1120),
      fontFamily: GoogleFonts.inter().fontFamily,
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0F172A),
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF1E293B),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF334155)),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF0F172A),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF334155)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF334155)),
        ),
      ),
    );
  }
}
