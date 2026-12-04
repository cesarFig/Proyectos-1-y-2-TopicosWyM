import 'package:flutter/material.dart';

import '../models/arreglo.dart';
import '../models/traslado.dart';
import '../theme.dart';

/// Cuadrícula de datos pequeños (título + valor) con ícono.
class DatoChico extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String valor;

  const DatoChico(this.icono, this.titulo, this.valor, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      color: Tema.humo,
      child: Row(
        children: [
          Icon(icono, size: 19, color: Tema.gris),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo.toUpperCase(), maxLines: 1, style: Tema.mayus(9, Tema.grisSuave)),
                const SizedBox(height: 3),
                Text(
                  valor,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Tema.serif(null, 15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dos columnas de [DatoChico] que se acomodan al ancho disponible.
class CuadriculaDatos extends StatelessWidget {
  final List<Widget> datos;

  const CuadriculaDatos({super.key, required this.datos});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, limites) {
      final columnas = limites.maxWidth > 520 ? 4 : 2;
      final ancho = (limites.maxWidth - (columnas - 1) * 8) / columnas;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final d in datos) SizedBox(width: ancho, child: d)],
      );
    });
  }
}

/// Medidas del arreglo (calculadas o del catálogo).
class TarjetaMedidas extends StatelessWidget {
  final Medidas medidas;

  const TarjetaMedidas({super.key, required this.medidas});

  @override
  Widget build(BuildContext context) {
    return CuadriculaDatos(datos: [
      DatoChico(Icons.height, 'Altura', '${medidas.alturaCm.toStringAsFixed(0)} cm'),
      DatoChico(Icons.open_in_full, 'Ancho aprox.', '≈ ${medidas.anchoCm.toStringAsFixed(0)} cm'),
      DatoChico(Icons.scale_outlined, 'Peso', '${medidas.pesoKg.toStringAsFixed(2)} kg'),
      DatoChico(Icons.sell_outlined, 'Valor', '\$${medidas.valorMxn.toStringAsFixed(0)}'),
    ]);
  }
}

/// Ruta y clima calculados desde la dirección del cliente.
class TarjetaTraslado extends StatelessWidget {
  final Traslado traslado;

  const TarjetaTraslado({super.key, required this.traslado});

  static IconData iconoClima(String clima) => switch (clima) {
        'soleado' => Icons.wb_sunny_outlined,
        'lluvia' => Icons.umbrella_outlined,
        _ => Icons.cloud_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final gris = Tema.nota().copyWith(fontSize: 12.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.place_outlined, color: Tema.tinta, size: 19),
            const SizedBox(width: 6),
            Expanded(child: Text(traslado.direccionEncontrada)),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const Icon(Icons.my_location, color: Tema.gris, size: 17),
            const SizedBox(width: 8),
            Expanded(child: Text('Sale de: ${traslado.origenDescripcion}', style: gris)),
          ],
        ),
        const SizedBox(height: 12),
        CuadriculaDatos(datos: [
          DatoChico(Icons.route_outlined, 'Distancia', '${traslado.distanciaKm.toStringAsFixed(1)} km'),
          DatoChico(Icons.map_outlined, 'Zona', Opciones.bonito(traslado.zonaDestino)),
          DatoChico(iconoClima(traslado.clima), 'Clima',
              '${Opciones.bonito(traslado.clima)}, ${traslado.temperaturaC.toStringAsFixed(0)} °C'),
          DatoChico(Icons.schedule, 'Entrega hoy', '${traslado.horaEntrega}:00 h'),
        ]),
        const SizedBox(height: 6),
        Text('Distancia: ${traslado.metodoDistancia}.', style: gris),
      ],
    );
  }
}
