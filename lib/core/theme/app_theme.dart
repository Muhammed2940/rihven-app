import 'package:flutter/material.dart';

/// Uygulama renkleri: zümrüt paleti + Rıhven logo renkleri.
/// Zümrüt: #051F20 · #0B2B26 · #163832 · #235347 · #8EB69B · #DAF1DE
/// Logo:   altın #C6993B · bordo #6E1823 · antrasit #181A18 · krem #F6F5F0
class AppColors {
  // Paletin kendisi (koyudan açığa)
  static const emerald900 = Color(0xFF051F20);
  static const emerald800 = Color(0xFF0B2B26);
  static const emerald700 = Color(0xFF163832);
  static const emerald600 = Color(0xFF235347);
  static const sage = Color(0xFF8EB69B);
  static const mint = Color(0xFFDAF1DE);

  // Rıhven logo renkleri (zümrüt ana renk olarak kalır; bunlar eşlik eder)
  static const gold = Color(0xFFC6993B); // altın / hardal: vurgu, rozet, çizgi
  static const bordo = Color(0xFF6E1823); // koyu kızıl: seyrek ikinci vurgu
  static const antrasit = Color(0xFF181A18); // koyu kütle, çok koyu yazı
  static const krem = Color(0xFFF6F5F0); // kırık beyaz: zemin

  // Altın ve bordonun türevleri
  static const goldDark = Color(0xFF8A6A24); // açık zeminde altın yazı/ikon
  static const goldLight = Color(0xFFE2C27F); // geçiş ve koyu zeminde altın
  static const goldSoft = Color(0xFFF6EEDB); // uyarı/bilgi kutusu zemini
  static const bordoSoft = Color(0xFFF5E6E8); // dolu/hata rozet zemini

  /// Grafik serileri (sırayla): zümrüt, altın, bordo, adaçayı, antrasit, koyu altın.
  static const chart = [emerald600, gold, bordo, sage, antrasit, goldDark];

  // Anlamsal adlar (uygulama bunları kullanır)
  static const primary = emerald600;
  static const primaryDark = emerald700;
  static const primaryLight = mint;

  /// AppBar ve vurgulu kartlar için zümrüt geçişi.
  static const primaryGradient = LinearGradient(
    colors: [emerald800, emerald600],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Petrol yeşili: alt menü ve profil üst alanı.
  static const petrol900 = Color(0xFF052E35);
  static const petrol700 = Color(0xFF0A4A52);
  static const petrol500 = Color(0xFF13656B);
  static const petrolGradient = LinearGradient(
    colors: [petrol900, petrol700, petrol500],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Vurgu (çizgi, nokta, ilerleme, rozet). Üzerine yazı gerekiyorsa [onAccent].
  static const accent = gold;
  static const onAccent = emerald900;

  static const background = krem;
  static const surface = Colors.white;
  static const text = emerald900;
  static const textMuted = Color(0xFF5E7A6E);
  static const error = Color(0xFFC0392B);
  static const success = Color(0xFF2E7D5B);
  static const divider = Color(0xFFDCE8E0);
  static const warning = Color(0xFFB7791F); // bağlanıyor, uyarı gibi geçici durumlar

  // Mushaf okuyucusu
  static const paper = Color(0xFFFBF5E6); // krem kâğıt
  static const paperDark = Color(0xFFF1E6CB); // kâğıt kenarı / süs zemini
  static const paperGold = Color(0xFFB8963E); // çerçeve ve süs altını
  static const paperInk = Color(0xFF1B1B18); // mushaf mürekkebi
}

class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      secondary: AppColors.accent,
      surface: AppColors.surface,
      error: AppColors.error,
    );
    final radius = BorderRadius.circular(12);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        // Alt köşeleri oval
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(22))),
        titleTextStyle: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 2,
        shadowColor: Colors.black12,
        shape: RoundedRectangleBorder(borderRadius: radius),
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: AppColors.primary)),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: AppColors.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: AppColors.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: AppColors.error),
        ),
      ),
      // Açık: zümrüt yol + beyaz topuz. Kapalı: açık yol, gri topuz ve ince kenar.
      // (Eskiden topuz da zümrüttü; açıkken yolla aynı renge girip görünmüyordu.)
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) {
          final on = s.contains(WidgetState.selected);
          if (s.contains(WidgetState.disabled)) {
            return on ? Colors.white.withValues(alpha: 0.85) : AppColors.textMuted.withValues(alpha: 0.35);
          }
          return on ? Colors.white : AppColors.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((s) {
          final on = s.contains(WidgetState.selected);
          if (s.contains(WidgetState.disabled)) {
            return on ? AppColors.primary.withValues(alpha: 0.35) : AppColors.divider.withValues(alpha: 0.6);
          }
          return on ? AppColors.primary : AppColors.divider;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? Colors.transparent
              : AppColors.textMuted.withValues(alpha: s.contains(WidgetState.disabled) ? 0.2 : 0.45),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (s.contains(WidgetState.disabled) ? AppColors.primary.withValues(alpha: 0.4) : AppColors.primary)
              : Colors.transparent,
        ),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        side: const BorderSide(color: AppColors.textMuted, width: 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: AppColors.primary,
        inactiveTrackColor: AppColors.primaryLight,
        thumbColor: AppColors.primary,
        overlayColor: Color(0x1F235347),
        valueIndicatorColor: AppColors.emerald800,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textMuted,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.divider, thickness: 1),
      listTileTheme: const ListTileThemeData(iconColor: AppColors.primary),
    );
  }
}
