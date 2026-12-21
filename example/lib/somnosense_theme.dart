import 'package:flutter/material.dart';

/// Color tokens and styling matching the SomnoSense AI Adaptive Day/Night UI.
class SomnoColors {
  // Light Theme (Tabs 0, 2, 3)
  static const Color bgLight = Color(0xFFF6F8FC);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color borderLight = Color(0xFFE6ECF5);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF64748B);

  // Brand & Accents
  static const Color indigo = Color(0xFF4F46E5);
  static const Color indigoDeep = Color(0xFF4338CA);
  static const Color sky = Color(0xFF0284C7);
  static const Color skyBright = Color(0xFF38BDF8);
  static const Color emerald = Color(0xFF10B981);
  static const Color emeraldDark = Color(0xFF047857);
  static const Color emeraldBright = Color(0xFF34D399);
  static const Color teal = Color(0xFF0D9488);
  static const Color tealBright = Color(0xFF2DD4BF);
  static const Color coral = Color(0xFFFB7185);
  static const Color crimson = Color(0xFFE11D48);
  static const Color crimsonDark = Color(0xFFBE123C);
  static const Color amber = Color(0xFFEA580C);
  static const Color amberBright = Color(0xFFF97316);
  static const Color indigoSoft = Color(0xFF818CF8);
  static const Color indigoLight = Color(0xFFA5B4FC);

  // Dark Night Recording Theme (Tab 1)
  static const Color nightTop = Color(0xFF070B16);
  static const Color nightMid = Color(0xFF0B1224);
  static const Color nightBottom = Color(0xFF070C18);
  static const Color nightCard = Color(0xE0111A2E);
  static const Color nightCardBorder = Color(0x2494A3B8);
  static const Color nightText = Color(0xFFF8FAFC);
  static const Color nightMuted = Color(0xFF94A3B8);
  static const Color nightSubtle = Color(0xFF64748B);

  static const LinearGradient primaryCtaGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [indigoDeep, indigo, sky],
  );

  static const LinearGradient stopCtaGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [crimson, crimsonDark],
  );

  static const LinearGradient syncReadyGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFEEF2FF), Color(0xFFECFDF5)],
  );

  static const LinearGradient adviceGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFFBEB), Color(0xFFFFF7ED)],
  );

  static BoxDecoration lightCardDecoration({bool highlighted = false}) {
    return BoxDecoration(
      color: cardLight,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: highlighted ? const Color(0x404F46E5) : borderLight,
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: highlighted
              ? const Color(0x124F46E5)
              : const Color(0x090F172A),
          blurRadius: highlighted ? 16 : 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  static BoxDecoration darkCardDecoration({Color? borderColor}) {
    return BoxDecoration(
      color: nightCard,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: borderColor ?? nightCardBorder,
        width: 1,
      ),
    );
  }
}
