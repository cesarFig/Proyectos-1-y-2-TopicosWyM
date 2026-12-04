import 'package:flutter/material.dart';

import '../models/recomendacion.dart';
import '../theme.dart';
import '../widgets/chip_nivel.dart';
import '../widgets/resumen_recomendacion.dart';
import 'consulta_folio_screen.dart';

/// Resultado de POST /traslados/api/recomendar/ (201) con el folio destacado.
class ResultadoScreen extends StatelessWidget {
  final Recomendacion recomendacion;

  const ResultadoScreen({super.key, required this.recomendacion});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TU ENVÍO')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Text('RECOMENDACIÓN LISTA', style: Tema.etiqueta(Tema.oro)),
          const SizedBox(height: 6),
          Text(
            'ESTE ENVÍO VIAJA COMO ${ChipNivel.textoDe(recomendacion.nivel)}',
            style: Tema.mayus(19),
          ),
          const SizedBox(height: 18),
          ResumenRecomendacion(r: recomendacion),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ConsultaFolioScreen(folioInicial: recomendacion.folio),
            )),
            icon: const Icon(Icons.inventory_2_outlined, size: 20),
            label: const Text('RASTREAR ESTE FOLIO'),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => Navigator.of(context).popUntil((ruta) => ruta.isFirst),
            icon: const Icon(Icons.storefront_outlined, size: 20),
            label: const Text('VOLVER AL CATÁLOGO'),
          ),
        ],
      ),
    );
  }
}
