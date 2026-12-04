import 'package:flutter/material.dart';

import '../theme.dart';

/// Etiqueta del nivel de cuidado: verde = estándar, rojo = frágil,
/// azul tinta = especial. Caja recta con mayúsculas espaciadas; tonos apagados.
///
/// También centraliza los nombres y descripciones de cada nivel para que el
/// resto de la app no repita `if (nivel == 'fragil') … else …`.
class ChipNivel extends StatelessWidget {
  final String nivel;
  final bool grande;

  const ChipNivel({super.key, required this.nivel, this.grande = false});

  static const Color verde = Color(0xFF3D6B45);
  static const Color rojo = Color(0xFF9E2A2B);
  static const Color azul = Color(0xFF2E3C5A);

  static Color colorDe(String nivel) => switch (nivel) {
        'fragil' => rojo,
        'especial' => azul,
        _ => verde,
      };

  /// En mayúsculas para la etiqueta: «FRÁGIL».
  static String textoDe(String nivel) => nombreDe(nivel).toUpperCase();

  /// Nombre normal: «Frágil».
  static String nombreDe(String nivel) => switch (nivel) {
        'fragil' => 'Frágil',
        'especial' => 'Especial',
        'estandar' => 'Estándar',
        _ => nivel,
      };

  static IconData iconoDe(String nivel) => switch (nivel) {
        'fragil' => Icons.shield_outlined,
        'especial' => Icons.workspace_premium_outlined,
        _ => Icons.check,
      };

  /// Qué implica cada nivel (coincide con traslados/cuidados.py).
  static String descripcionDe(String nivel) => switch (nivel) {
        'fragil' => 'Viaja como frágil: camioneta con clima y empaque rígido.',
        'especial' => 'Viaja como especial: camioneta dedicada, anclajes y entrega en mano.',
        _ => 'Viaja como estándar: moto con caja y papel kraft.',
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: grande ? 18 : 10, vertical: grande ? 10 : 5),
      color: colorDe(nivel),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconoDe(nivel), color: Colors.white, size: grande ? 18 : 13),
          SizedBox(width: grande ? 10 : 6),
          Text(textoDe(nivel), style: Tema.mayus(grande ? 14 : 10, Colors.white)),
        ],
      ),
    );
  }
}
