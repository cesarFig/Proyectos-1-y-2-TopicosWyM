import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Estilo editorial de boutique floral (inspirado en tiendas de lujo):
///   - monocromático: blanco, casi negro y grises; la foto pone el color;
///   - todo en serif (PT Serif), títulos en MAYÚSCULAS muy espaciadas y de
///     peso regular;
///   - esquinas rectas, bordes finos de 1 px y sin sombras;
///   - botones negros cuadrados con texto en mayúsculas espaciadas.
class Tema {
  /// Las fuentes se descargan de Google Fonts la primera vez y quedan en
  /// caché. Las pruebas lo ponen en false para no usar internet.
  static bool fuentesDeInternet = true;

  static const Color tinta = Color(0xFF1C1C1C); // texto y botones
  static const Color gris = Color(0xFF6E6E6E); // texto secundario
  static const Color grisSuave = Color(0xFF9A9A9A); // precios, ayudas
  static const Color niebla = Color(0xFFEFEFEF); // secciones grises
  static const Color humo = Color(0xFFF6F6F6); // cajas de datos
  static const Color borde = Color(0xFFDCDCDC); // líneas de 1 px
  static const Color blanco = Colors.white;

  // Nombres de la versión anterior (algunos widgets aún los usan).
  static const Color vino = tinta;
  static const Color vinoOscuro = Colors.black;
  static const Color rubor = niebla;
  static const Color marfil = blanco;
  static const Color oro = gris;
  static const Color salvia = tinta;
  static const Color rosa = tinta;
  static const Color rosaClaro = niebla;
  static const Color crema = blanco;

  static TextStyle _fuente(TextStyle estilo) => fuentesDeInternet
      ? GoogleFonts.ptSerif(textStyle: estilo)
      : estilo.copyWith(fontFamilyFallback: const ['Georgia', 'Times New Roman', 'serif']);

  /// Títulos en serif de peso regular (como la referencia).
  static TextStyle serif([TextStyle? base, double? tamano, FontWeight? peso]) {
    return _fuente((base ?? const TextStyle()).copyWith(
      fontSize: tamano,
      fontWeight: peso ?? FontWeight.w400,
      color: base?.color ?? tinta,
    ));
  }

  /// Texto corrido (también serif en este estilo).
  static TextStyle sans([TextStyle? base]) =>
      _fuente((base ?? const TextStyle()).copyWith(color: base?.color ?? tinta));

  /// Títulos en mayúsculas espaciadas. El texto se pasa ya en mayúsculas.
  static TextStyle mayus([double tamano = 14, Color color = tinta]) => _fuente(TextStyle(
        fontSize: tamano,
        letterSpacing: tamano * 0.18,
        fontWeight: FontWeight.w400,
        color: color,
        height: 1.5,
      ));

  /// Etiqueta pequeña en mayúsculas espaciadas (p. ej. "COLECCIÓN").
  static TextStyle etiqueta([Color color = gris, double tamano = 11]) => mayus(tamano, color);

  /// Cursiva para notas, como los avisos de la referencia.
  static TextStyle nota([Color color = gris]) => _fuente(TextStyle(
        fontSize: 13.5,
        fontStyle: FontStyle.italic,
        color: color,
        height: 1.6,
      ));

  static const List<BoxShadow> sombra = [];

  static ThemeData claro() {
    final esquema = ColorScheme.fromSeed(seedColor: tinta).copyWith(
      primary: tinta,
      onPrimary: blanco,
      secondary: tinta,
      onSecondary: blanco,
      tertiary: gris,
      surface: blanco,
      onSurface: tinta,
      onSurfaceVariant: gris,
      primaryContainer: niebla,
      onPrimaryContainer: tinta,
      surfaceContainerHighest: humo,
      outline: borde,
      outlineVariant: borde,
      error: const Color(0xFF9E2A2B),
    );
    final base = ThemeData(useMaterial3: true, colorScheme: esquema);
    // GoogleFonts.ptSerif() registra y descarga la fuente; se aplica por familia.
    final textos = base.textTheme.apply(
      fontFamily: fuentesDeInternet ? GoogleFonts.ptSerif().fontFamily : null,
      bodyColor: tinta,
      displayColor: tinta,
    );

    const recto = RoundedRectangleBorder(borderRadius: BorderRadius.zero);
    OutlineInputBorder linea(Color c, [double ancho = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: c, width: ancho),
        );
    final textoBoton = mayus(13, blanco);

    return base.copyWith(
      scaffoldBackgroundColor: blanco,
      textTheme: textos,
      appBarTheme: AppBarTheme(
        backgroundColor: blanco,
        foregroundColor: tinta,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: mayus(14),
        shape: const Border(bottom: BorderSide(color: borde)),
      ),
      cardTheme: const CardThemeData(
        color: blanco,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: borde),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: blanco,
        border: linea(borde),
        enabledBorder: linea(borde),
        focusedBorder: linea(tinta),
        errorBorder: linea(esquema.error),
        focusedErrorBorder: linea(esquema.error),
        labelStyle: sans(const TextStyle(color: gris)),
        floatingLabelStyle: sans(const TextStyle(color: tinta)),
        hintStyle: sans(const TextStyle(color: grisSuave)),
        helperStyle: nota(),
        prefixIconColor: gris,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tinta,
          foregroundColor: blanco,
          disabledBackgroundColor: const Color(0xFF8C8C8C),
          disabledForegroundColor: blanco,
          minimumSize: const Size.fromHeight(52),
          shape: recto,
          textStyle: textoBoton,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tinta,
          minimumSize: const Size.fromHeight(50),
          side: const BorderSide(color: tinta),
          shape: recto,
          textStyle: mayus(13),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tinta,
          shape: recto,
          textStyle: mayus(12),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(shape: recto, foregroundColor: tinta),
      ),
      chipTheme: ChipThemeData(
        shape: recto,
        side: const BorderSide(color: borde),
        backgroundColor: blanco,
        labelStyle: sans(const TextStyle(fontSize: 13)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: blanco,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        indicatorShape: recto,
        elevation: 0,
        height: 66,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => mayus(10, s.contains(WidgetState.selected) ? tinta : grisSuave),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? tinta : grisSuave, size: 22),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(blanco),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? tinta : const Color(0xFFD2D2D2),
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: recto,
        side: const BorderSide(color: tinta),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? tinta : blanco,
        ),
      ),
      dividerTheme: const DividerThemeData(color: borde, thickness: 1, space: 1),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: tinta),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: tinta,
        contentTextStyle: sans(const TextStyle(color: blanco)),
        shape: recto,
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        shape: Border(),
        collapsedShape: Border(),
        iconColor: tinta,
      ),
      popupMenuTheme: const PopupMenuThemeData(shape: recto, color: blanco),
    );
  }
}
