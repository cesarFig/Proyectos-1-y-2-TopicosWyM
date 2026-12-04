import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Franja negra de anuncio en la parte superior.
class BarraAnuncio extends StatelessWidget {
  final String texto;

  const BarraAnuncio({super.key, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Tema.tinta,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      child: Text(
        texto.toUpperCase(),
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Tema.mayus(10, Colors.white),
      ),
    );
  }
}

/// Logotipo tipográfico centrado: "FLORISTERÍA" y debajo "TRASLADOS".
class Logotipo extends StatelessWidget {
  final double tamano;

  const Logotipo({super.key, this.tamano = 26});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('FLORISTERÍA', style: Tema.mayus(tamano).copyWith(letterSpacing: tamano * 0.12, height: 1)),
        const SizedBox(height: 6),
        Text('TRASLADOS', style: Tema.mayus(tamano * 0.36, Tema.gris).copyWith(letterSpacing: tamano * 0.16)),
      ],
    );
  }
}

/// Título de sección centrado en mayúsculas espaciadas.
class TituloSeccion extends StatelessWidget {
  final String texto;
  final String? subtitulo;
  final TextAlign alineacion;

  const TituloSeccion(this.texto, {super.key, this.subtitulo, this.alineacion = TextAlign.center});

  @override
  Widget build(BuildContext context) {
    final centrado = alineacion == TextAlign.center;
    return Column(
      crossAxisAlignment: centrado ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(texto.toUpperCase(), textAlign: alineacion, style: Tema.mayus(19)),
        if (subtitulo != null) ...[
          const SizedBox(height: 8),
          Text(subtitulo!, textAlign: alineacion, style: Tema.nota()),
        ],
      ],
    );
  }
}

/// Etiqueta de campo, como "Fecha:" en la referencia.
class EtiquetaCampo extends StatelessWidget {
  final String texto;

  const EtiquetaCampo(this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text('$texto:', style: Tema.sans(const TextStyle(fontSize: 14))),
    );
  }
}

/// Opción en caja rectangular de borde fino; la elegida lleva borde oscuro.
class CajaOpcion extends StatelessWidget {
  final String texto;
  final bool seleccionada;
  final VoidCallback? onTap;

  const CajaOpcion({super.key, required this.texto, required this.seleccionada, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Tema.blanco,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            border: Border.all(
              color: seleccionada ? Tema.tinta : Tema.borde,
              width: seleccionada ? 1.4 : 1,
            ),
          ),
          child: Text(
            texto,
            style: Tema.sans(TextStyle(
              fontSize: 13.5,
              color: seleccionada ? Tema.tinta : Tema.gris,
            )),
          ),
        ),
      ),
    );
  }
}

/// Grupo de [CajaOpcion] con selección única.
class GrupoOpciones extends StatelessWidget {
  final List<String> opciones;
  final String valor;
  final String Function(String) texto;
  final ValueChanged<String> onCambio;

  const GrupoOpciones({
    super.key,
    required this.opciones,
    required this.valor,
    required this.texto,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in opciones)
          CajaOpcion(
            texto: texto(o),
            seleccionada: o == valor,
            onTap: o == valor ? null : () => onCambio(o),
          ),
      ],
    );
  }
}

/// Selector de cantidad  −  12  +  (como el de la referencia), editable.
class SelectorCantidad extends StatelessWidget {
  final TextEditingController controlador;
  final int minimo;
  final int maximo;
  final VoidCallback onCambio;
  final String? Function(String?)? validador;

  const SelectorCantidad({
    super.key,
    required this.controlador,
    required this.onCambio,
    this.minimo = 1,
    this.maximo = 500,
    this.validador,
  });

  void _sumar(int delta) {
    final actual = int.tryParse(controlador.text) ?? minimo;
    final nuevo = (actual + delta).clamp(minimo, maximo);
    controlador.text = '$nuevo';
    onCambio();
  }

  @override
  Widget build(BuildContext context) {
    Widget boton(IconData icono, int delta) => InkWell(
          onTap: () => _sumar(delta),
          onLongPress: () => _sumar(delta * 10),
          child: SizedBox(width: 48, height: 48, child: Icon(icono, size: 18)),
        );
    return Container(
      width: 180,
      decoration: BoxDecoration(border: Border.all(color: Tema.borde)),
      child: Row(
        children: [
          boton(Icons.remove, -1),
          Expanded(
            child: TextFormField(
              controller: controlador,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: Tema.sans(const TextStyle(fontSize: 15)),
              decoration: const InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 14),
                errorStyle: TextStyle(height: 0, fontSize: 0),
              ),
              validator: validador,
              onChanged: (_) => onCambio(),
            ),
          ),
          boton(Icons.add, 1),
        ],
      ),
    );
  }
}

/// Precio con el formato de la referencia: "$1,150" en gris espaciado.
String formatoPrecio(double valor) {
  final entero = valor.round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < entero.length; i++) {
    if (i > 0 && (entero.length - i) % 3 == 0) buffer.write(',');
    buffer.write(entero[i]);
  }
  return '\$$buffer MXN';
}
