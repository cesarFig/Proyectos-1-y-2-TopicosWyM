import 'package:flutter/material.dart';

import '../models/recomendacion.dart';

/// Los pasos 1 a 6 que manda el backend, como en el template HTML de clase.
class ListaProceso extends StatelessWidget {
  final List<PasoProceso> pasos;

  const ListaProceso({super.key, required this.pasos});

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    if (pasos.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(8),
        child: Text('El backend no mandó el proceso para este registro.'),
      );
    }
    return Column(
      children: [
        for (final paso in pasos)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: esquema.primary,
                  child: Text(
                    '${paso.paso}',
                    style: TextStyle(
                      color: esquema.onPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(paso.titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(paso.detalle, style: TextStyle(color: esquema.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
