import 'package:flutter/material.dart';

import '../models/arreglo.dart';
import '../theme.dart';
import 'imagen_arreglo.dart';
import 'marca.dart';

/// Producto del catálogo al estilo boutique: foto vertical, nombre centrado en
/// mayúsculas espaciadas y precio en gris debajo.
class TarjetaArreglo extends StatelessWidget {
  final Arreglo arreglo;
  final VoidCallback? onTap;

  const TarjetaArreglo({super.key, required this.arreglo, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ImagenArreglo(url: arreglo.imagenUrl, florPrincipal: arreglo.florPrincipal),
                if (arreglo.floreroVidrio || arreglo.incluyeAgua)
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Container(
                      color: Tema.blanco,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Text(
                        [if (arreglo.floreroVidrio) 'VIDRIO', if (arreglo.incluyeAgua) 'AGUA'].join(' · '),
                        style: Tema.mayus(9),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 74,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 12, 6, 0),
              child: Column(
                children: [
                  Text(
                    arreglo.nombre.toUpperCase(),
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: Tema.mayus(11.5).copyWith(height: 1.45),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatoPrecio(arreglo.precioMxn),
                    style: Tema.mayus(11, Tema.grisSuave),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
