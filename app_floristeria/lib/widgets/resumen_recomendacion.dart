import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/recomendacion.dart';
import '../theme.dart';
import 'chip_nivel.dart';
import 'lista_proceso.dart';
import 'tarjeta_traslado.dart';

/// Todo lo que se muestra de una recomendación. Lo usan la pantalla de
/// Resultado (recién calculada) y la de Rastrear envío.
class ResumenRecomendacion extends StatelessWidget {
  final Recomendacion r;

  const ResumenRecomendacion({super.key, required this.r});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TarjetaFolio(folio: r.folio),
        const SizedBox(height: 14),
        _TarjetaNivel(r: r),
        if (r.corregidoPorReglas) AvisoCorreccion(r: r),
        if (r.traslado != null)
          _Seccion(
            etiqueta: 'ENTREGA',
            titulo: 'Ruta y clima',
            child: TarjetaTraslado(traslado: r.traslado!),
          ),
        if (r.plan != null)
          _Seccion(etiqueta: 'LOGÍSTICA', titulo: 'Plan de traslado', child: _Plan(plan: r.plan!)),
        _Seccion(
          etiqueta: 'MODELO',
          titulo: 'Ranking de probabilidades',
          child: Column(
            children: [
              for (final opcion in r.ranking)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: BarraConfianza(
                    etiqueta: ChipNivel.nombreDe(opcion.nivel),
                    valor: opcion.confianza,
                    color: ChipNivel.colorDe(opcion.nivel),
                    tachado: r.descartados.any((d) => d.nivel == opcion.nivel),
                  ),
                ),
            ],
          ),
        ),
        if (r.proceso.isNotEmpty)
          _Seccion(
            etiqueta: 'TRANSPARENCIA',
            titulo: 'Cómo se decidió',
            child: ListaProceso(pasos: r.proceso),
          ),
      ],
    );
  }
}

/// El folio destacado como un comprobante, con botón para copiarlo.
class TarjetaFolio extends StatelessWidget {
  final String folio;

  const TarjetaFolio({super.key, required this.folio});

  Future<void> _copiar(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: folio));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Folio $folio copiado')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Tema.tinta,
      padding: const EdgeInsets.fromLTRB(22, 20, 14, 20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('FOLIO DEL ENVÍO', style: Tema.mayus(10, const Color(0xFFBDBDBD))),
                const SizedBox(height: 8),
                Text(folio, style: Tema.mayus(26, Colors.white).copyWith(letterSpacing: 8, height: 1.1)),
                const SizedBox(height: 8),
                Text(
                  'Guárdalo para rastrear el envío.',
                  style: Tema.nota(const Color(0xFFBDBDBD)).copyWith(fontSize: 12.5),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: () => _copiar(context),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(border: Border.all(color: const Color(0xFF5A5A5A))),
              child: const Icon(Icons.copy_outlined, color: Colors.white, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

/// Nivel final, confianza y motivo.
class _TarjetaNivel extends StatelessWidget {
  final Recomendacion r;

  const _TarjetaNivel({required this.r});

  @override
  Widget build(BuildContext context) {
    final color = ChipNivel.colorDe(r.nivel);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('NIVEL DE CUIDADO', style: Tema.etiqueta()),
            if (r.nombreArreglo != null) ...[
              const SizedBox(height: 6),
              Text(r.nombreArreglo!.toUpperCase(), style: Tema.mayus(14)),
            ],
            const SizedBox(height: 14),
            ChipNivel(nivel: r.nivel, grande: true),
            const SizedBox(height: 18),
            BarraConfianza(
              etiqueta: 'Confianza del modelo en este nivel',
              valor: r.confianza,
              color: color,
            ),
            const SizedBox(height: 14),
            Text(
              r.motivo,
              style: Tema.sans(const TextStyle(height: 1.6, color: Color(0xFF3F3F3F))),
            ),
            const SizedBox(height: 4),
            Text(
              'Modelo: ${r.modeloNombre}',
              style: Tema.sans(const TextStyle(color: Tema.gris, fontSize: 12.5)),
            ),
          ],
        ),
      ),
    );
  }
}

/// "El modelo prefería X; las reglas lo corrigieron" + la regla aplicada.
class AvisoCorreccion extends StatelessWidget {
  final Recomendacion r;

  const AvisoCorreccion({super.key, required this.r});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: const BoxDecoration(
        color: Tema.humo,
        border: Border(left: BorderSide(color: Tema.tinta, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('CORREGIDO POR LAS REGLAS', style: Tema.mayus(10, Tema.gris)),
          const SizedBox(height: 6),
          Text(
            'El modelo prefería ${r.preferidoPorModelo}; las reglas lo corrigieron.',
            style: Tema.sans(const TextStyle(fontSize: 14.5, height: 1.5)),
          ),
          if (r.reglaAplicada != null) ...[
            const SizedBox(height: 4),
            Text('Regla: ${r.reglaAplicada}', style: Tema.nota()),
          ],
        ],
      ),
    );
  }
}

/// Barra horizontal de 0 a 100 %.
class BarraConfianza extends StatelessWidget {
  final String etiqueta;
  final double valor;
  final Color color;
  final bool tachado;

  const BarraConfianza({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.color,
    this.tachado = false,
  });

  @override
  Widget build(BuildContext context) {
    final porcentaje = (valor * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tachado ? '$etiqueta · descartado por reglas' : etiqueta,
                style: Tema.sans(TextStyle(
                  fontSize: 13.5,
                  decoration: tachado ? TextDecoration.lineThrough : null,
                  color: tachado ? Tema.gris : Tema.tinta,
                )),
              ),
            ),
            Text('$porcentaje %', style: Tema.sans(const TextStyle(fontWeight: FontWeight.w700))),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: valor.clamp(0, 1).toDouble(),
          minHeight: 4,
          color: tachado ? const Color(0xFFC4C4C4) : color,
          backgroundColor: Tema.niebla,
        ),
      ],
    );
  }
}

class _Plan extends StatelessWidget {
  final PlanTraslado plan;

  const _Plan({required this.plan});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Fila(Icons.timer_outlined, 'Tiempo estimado', '${plan.minutos} min'),
        _Fila(Icons.local_shipping_outlined, 'Vehículo', plan.vehiculo),
        _Fila(Icons.inventory_2_outlined, 'Empaque', plan.empaque),
        _Fila(Icons.payments_outlined, 'Costo extra', '\$${plan.costoExtraMxn.toStringAsFixed(0)} MXN'),
        _Fila(Icons.info_outline, 'Indicación', plan.indicacion, ultima: true),
      ],
    );
  }
}

class _Fila extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String valor;
  final bool ultima;

  const _Fila(this.icono, this.titulo, this.valor, {this.ultima = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: ultima ? null : const Border(bottom: BorderSide(color: Tema.borde)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 19, color: Tema.gris),
          const SizedBox(width: 12),
          SizedBox(
            width: 110,
            child: Text(titulo, style: Tema.sans(const TextStyle(color: Tema.gris, fontSize: 13.5))),
          ),
          Expanded(
            child: Text(
              valor,
              textAlign: TextAlign.end,
              style: Tema.sans(const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  final String etiqueta;
  final String titulo;
  final Widget child;

  const _Seccion({required this.etiqueta, required this.titulo, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(etiqueta, style: Tema.mayus(9.5, Tema.grisSuave)),
            const SizedBox(height: 6),
            Text(titulo.toUpperCase(), style: Tema.mayus(15)),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}
