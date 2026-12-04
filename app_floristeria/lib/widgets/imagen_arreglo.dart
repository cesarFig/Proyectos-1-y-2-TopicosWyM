import 'package:flutter/material.dart';

import '../theme.dart';

/// Foto del arreglo. Si no tiene `imagen_url` (o la imagen no carga) muestra
/// un placeholder neutro en gris, con el nombre de la flor.
///
/// Las URLs se capturan en el admin de Django (Arreglos → "URL de la imagen").
class ImagenArreglo extends StatelessWidget {
  final String? url;
  final String florPrincipal;
  final double? alto;
  final BorderRadius radio;

  /// Versión pequeña (miniaturas): solo el ícono.
  final bool compacta;

  const ImagenArreglo({
    super.key,
    required this.url,
    required this.florPrincipal,
    this.alto,
    this.radio = BorderRadius.zero,
    this.compacta = false,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = _Placeholder(florPrincipal: florPrincipal, compacta: compacta);
    final enlace = url?.trim() ?? '';
    return ClipRRect(
      borderRadius: radio,
      child: SizedBox(
        height: alto,
        width: double.infinity,
        child: enlace.isEmpty
            ? placeholder
            : Image.network(
                enlace,
                fit: BoxFit.cover,
                loadingBuilder: (context, imagen, progreso) => progreso == null
                    ? imagen
                    : Stack(fit: StackFit.expand, children: [
                        placeholder,
                        const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 1.2, color: Tema.gris),
                          ),
                        ),
                      ]),
                errorBuilder: (context, error, pila) => placeholder,
              ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  final String florPrincipal;
  final bool compacta;

  const _Placeholder({required this.florPrincipal, required this.compacta});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFEDEBE8), Color(0xFFE0DDD9)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.local_florist_outlined,
              size: compacta ? 22 : 34,
              color: const Color(0xFFA9A49F),
            ),
            if (!compacta) ...[
              const SizedBox(height: 10),
              Text(florPrincipal.toUpperCase(), style: Tema.mayus(10, const Color(0xFF8F8A85))),
              const SizedBox(height: 2),
              Text('Imagen próximamente', style: Tema.nota(const Color(0xFFA09B96)).copyWith(fontSize: 11.5)),
            ],
          ],
        ),
      ),
    );
  }
}
