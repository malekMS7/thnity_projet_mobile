import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// Charte graphique de l'Objectif 4
class AppColors {
  static const petrol = Color(0xFF0F4C5C);
  static const orange = Color(0xFFE36414);
  static const cream = Color(0xFFF4F1EA);
  static const ink = Color(0xFF1B1F23);
  static const green = Color(0xFF1F7A5A);
  static const red = Color(0xFFB42318);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.petrol,
      primary: AppColors.petrol,
      secondary: AppColors.orange,
    ),
    scaffoldBackgroundColor: Colors.white,
  );
  return base.copyWith(
    textTheme: GoogleFonts.interTextTheme(base.textTheme),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.petrol,
      elevation: 0,
      titleTextStyle: GoogleFonts.poppins(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: AppColors.petrol,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.cream,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.orange,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(48), // zone tactile >= 44 px
        textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      indicatorColor: Color(0xFFDCEBEE),
    ),
  );
}

// Pastille de statut de réservation ou de trajet
class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});
  static const _labels = {
    'pending': 'En attente',
    'accepted': 'Acceptée',
    'refused': 'Refusée',
    'cancelled': 'Annulée',
    'done': 'Terminé',
    'open': 'Ouvert',
    'full': 'Complet',
    'resolved': 'Résolu',
    'dismissed': 'Classé',
  };

  @override
  Widget build(BuildContext context) {
    final c = {
      'accepted': AppColors.green,
      'open': AppColors.green,
      'resolved': AppColors.green,
      'refused': AppColors.red,
      'cancelled': AppColors.red,
      'done': AppColors.petrol,
      'full': AppColors.petrol,
      'dismissed': AppColors.ink,
    }[status] ?? AppColors.orange;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _labels[status] ?? status,
        style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}
