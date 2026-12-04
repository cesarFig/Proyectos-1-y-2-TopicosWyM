import 'package:flutter/material.dart';

import '../theme.dart';

/// Indicador de carga con un texto que dice qué se está esperando.
class VistaCarga extends StatelessWidget {
  final String mensaje;

  const VistaCarga({super.key, this.mensaje = 'Cargando…'});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(height: 14),
          Text(mensaje, style: Tema.sans(const TextStyle(color: Tema.gris))),
        ],
      ),
    );
  }
}

/// Mensaje centrado con ícono en círculo (vacío o informativo).
class VistaVacia extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String mensaje;
  final Widget? accion;
  final Color color;

  const VistaVacia({
    super.key,
    required this.icono,
    required this.titulo,
    required this.mensaje,
    this.accion,
    this.color = Tema.vino,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 30, color: color),
            const SizedBox(height: 16),
            Text(titulo.toUpperCase(), style: Tema.mayus(14), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(mensaje, textAlign: TextAlign.center, style: Tema.nota()),
            if (accion != null) ...[const SizedBox(height: 18), accion!],
          ],
        ),
      ),
    );
  }
}

/// Error a pantalla completa con botón de reintentar.
class VistaError extends StatelessWidget {
  final String mensaje;
  final VoidCallback? onReintentar;

  const VistaError({super.key, required this.mensaje, this.onReintentar});

  @override
  Widget build(BuildContext context) {
    return VistaVacia(
      icono: Icons.cloud_off_outlined,
      titulo: 'No pudimos conectar',
      mensaje: mensaje,
      color: Theme.of(context).colorScheme.error,
      accion: onReintentar == null
          ? null
          : SizedBox(
              width: 200,
              child: OutlinedButton.icon(
                onPressed: onReintentar,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('REINTENTAR'),
              ),
            ),
    );
  }
}

/// Aviso de error dentro de un formulario (no reemplaza la pantalla).
class AvisoError extends StatelessWidget {
  final String mensaje;

  const AvisoError({super.key, required this.mensaje});

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: error.withValues(alpha: 0.06),
        border: Border(left: BorderSide(color: error, width: 2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(mensaje, style: Tema.sans(TextStyle(color: error, height: 1.4))),
          ),
        ],
      ),
    );
  }
}
