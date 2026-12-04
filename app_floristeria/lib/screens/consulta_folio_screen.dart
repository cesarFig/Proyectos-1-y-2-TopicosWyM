import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/arreglo.dart';
import '../models/recomendacion.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../widgets/chip_nivel.dart';
import '../widgets/estados.dart';
import '../widgets/marca.dart';
import '../widgets/resumen_recomendacion.dart';
import '../widgets/tarjeta_traslado.dart';

/// Rastrear un envío guardado (`GET /traslados/api/envios/<folio>/`).
///
/// Diseño: portada gris con el folio en 8 casillas (como un código), botón
/// negro y, al encontrarlo, un comprobante con la línea de tiempo del envío
/// (registro → nivel → ruta → plan) y el detalle del modelo plegado al final.
///
/// Es la pestaña "Rastrear" de la barra inferior y también se abre desde el
/// Resultado con [folioInicial] para buscarlo de inmediato.
class ConsultaFolioScreen extends StatefulWidget {
  final String? folioInicial;

  const ConsultaFolioScreen({super.key, this.folioInicial});

  @override
  State<ConsultaFolioScreen> createState() => _ConsultaFolioScreenState();
}

class _ConsultaFolioScreenState extends State<ConsultaFolioScreen> {
  static final _hex = RegExp(r'^[0-9A-F]{8}$');

  late final TextEditingController _folio;
  final _foco = FocusNode();
  bool _cargando = false;
  String? _error;
  Recomendacion? _envio;

  @override
  void initState() {
    super.initState();
    _folio = TextEditingController(text: widget.folioInicial ?? '');
    if (widget.folioInicial != null) {
      // Fuera del ciclo de dibujo (no en addPostFrameCallback): así la
      // búsqueda no coincide con la actualización del mouse que Flutter hace
      // al terminar la transición de pantalla.
      Timer.run(() {
        if (mounted) _buscar();
      });
    }
  }

  @override
  void dispose() {
    _folio.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    final folio = _folio.text.trim().toUpperCase();
    if (!_hex.hasMatch(folio)) {
      setState(() {
        _error = 'El folio tiene 8 caracteres: números y letras de la A a la F.';
        _envio = null;
      });
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _cargando = true;
      _error = null;
      _envio = null;
    });
    try {
      final envio = await context.read<ApiService>().consultarEnvio(folio);
      if (mounted) setState(() => _envio = envio);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  void _nuevaBusqueda() {
    setState(() {
      _envio = null;
      _error = null;
      _folio.clear();
    });
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) _foco.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final puedeRegresar = Navigator.of(context).canPop();
    return Scaffold(
      appBar: puedeRegresar ? AppBar(title: const Text('RASTREAR ENVÍO')) : null,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _Portada(
              folio: _folio,
              foco: _foco,
              cargando: _cargando,
              alBuscar: _buscar,
              alCambiar: () => setState(() => _error = null),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 40),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                child: _contenido(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _contenido() {
    if (_cargando) {
      return const Padding(
        key: ValueKey('cargando'),
        padding: EdgeInsets.symmetric(vertical: 40),
        child: VistaCarga(mensaje: 'Buscando tu envío…'),
      );
    }
    if (_error != null) {
      return Column(
        key: const ValueKey('error'),
        children: [AvisoError(mensaje: _error!), const SizedBox(height: 28), const _ComoFunciona()],
      );
    }
    if (_envio != null) {
      return _Comprobante(
        key: ValueKey(_envio!.folio),
        envio: _envio!,
        alNuevaBusqueda: _nuevaBusqueda,
      );
    }
    return const _ComoFunciona(key: ValueKey('vacio'));
  }
}

// ---------------------------------------------------------------------------
// Portada: título, casillas del folio y botón
// ---------------------------------------------------------------------------

class _Portada extends StatelessWidget {
  final TextEditingController folio;
  final FocusNode foco;
  final bool cargando;
  final VoidCallback alBuscar;
  final VoidCallback alCambiar;

  const _Portada({
    required this.folio,
    required this.foco,
    required this.cargando,
    required this.alBuscar,
    required this.alCambiar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Tema.niebla,
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            children: [
              Text('SEGUIMIENTO', style: Tema.mayus(10, Tema.grisSuave)),
              const SizedBox(height: 10),
              Text('RASTREA TU ENVÍO', textAlign: TextAlign.center, style: Tema.mayus(21)),
              const SizedBox(height: 10),
              Text(
                'Escribe el folio de 8 caracteres que recibiste\nal generar la recomendación.',
                textAlign: TextAlign.center,
                style: Tema.nota(),
              ),
              const SizedBox(height: 28),
              _CasillasFolio(
                controlador: folio,
                foco: foco,
                alEnviar: alBuscar,
                alCambiar: alCambiar,
              ),
              const SizedBox(height: 22),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: folio,
                builder: (context, valor, _) => FilledButton(
                  onPressed: cargando || valor.text.length != 8 ? null : alBuscar,
                  child: Text(cargando ? 'BUSCANDO…' : 'RASTREAR'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ocho casillas rectas que muestran el folio letra por letra. Detrás hay un
/// único TextField transparente que recibe el teclado (y el pegado).
class _CasillasFolio extends StatelessWidget {
  final TextEditingController controlador;
  final FocusNode foco;
  final VoidCallback alEnviar;
  final VoidCallback alCambiar;

  const _CasillasFolio({
    required this.controlador,
    required this.foco,
    required this.alEnviar,
    required this.alCambiar,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ListenableBuilder(
          listenable: Listenable.merge([controlador, foco]),
          builder: (context, _) {
            final texto = controlador.text;
            return Row(
              children: [
                for (var i = 0; i < 8; i++) ...[
                  if (i == 4) const SizedBox(width: 10), // separa 4 + 4
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: _Casilla(
                        caracter: i < texto.length ? texto[i] : '',
                        activa: foco.hasFocus && (i == texto.length || (texto.length == 8 && i == 7)),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        Positioned.fill(
          child: TextField(
            controller: controlador,
            focusNode: foco,
            maxLength: 8,
            autocorrect: false,
            enableSuggestions: false,
            showCursor: false,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.search,
            keyboardType: TextInputType.visiblePassword,
            style: const TextStyle(color: Colors.transparent, fontSize: 1),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F]')),
              _Mayusculas(),
            ],
            decoration: const InputDecoration(
              counterText: '',
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
            onChanged: (_) => alCambiar(),
            onSubmitted: (_) => alEnviar(),
          ),
        ),
      ],
    );
  }
}

class _Casilla extends StatelessWidget {
  final String caracter;
  final bool activa;

  const _Casilla({required this.caracter, required this.activa});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: 58,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Tema.blanco,
        border: Border.all(
          color: activa || caracter.isNotEmpty ? Tema.tinta : Tema.borde,
          width: activa ? 1.6 : 1,
        ),
      ),
      child: Text(caracter, style: Tema.serif(null, 22)),
    );
  }
}

/// Convierte a mayúsculas conservando la posición del cursor.
class _Mayusculas extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue anterior, TextEditingValue nuevo) {
    return nuevo.copyWith(text: nuevo.text.toUpperCase());
  }
}

// ---------------------------------------------------------------------------
// Estado vacío: tres pasos en fila
// ---------------------------------------------------------------------------

class _ComoFunciona extends StatelessWidget {
  const _ComoFunciona({super.key});

  @override
  Widget build(BuildContext context) {
    Widget paso(String numero, String titulo, String texto) => Expanded(
          child: Column(
            children: [
              Text(numero, style: Tema.serif(const TextStyle(color: Tema.grisSuave), 26)),
              const SizedBox(height: 8),
              Text(titulo, textAlign: TextAlign.center, style: Tema.mayus(10.5)),
              const SizedBox(height: 6),
              Text(texto, textAlign: TextAlign.center, style: Tema.nota().copyWith(fontSize: 12.5)),
            ],
          ),
        );
    return Column(
      children: [
        Text('CÓMO FUNCIONA', style: Tema.mayus(12)),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            paso('01', 'ELIGE', 'Un arreglo del catálogo o diseña el tuyo.'),
            const SizedBox(width: 12),
            paso('02', 'PROGRAMA', 'Escribe la dirección y obtén tu folio.'),
            const SizedBox(width: 12),
            paso('03', 'RASTREA', 'Escribe el folio aquí para ver tu envío.'),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Comprobante: cabecera + línea de tiempo + detalle plegado
// ---------------------------------------------------------------------------

class _Comprobante extends StatelessWidget {
  final Recomendacion envio;
  final VoidCallback alNuevaBusqueda;

  const _Comprobante({super.key, required this.envio, required this.alNuevaBusqueda});

  static String _fecha(DateTime f) {
    const meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    String d(int n) => n.toString().padLeft(2, '0');
    return '${f.day} ${meses[f.month - 1]} ${f.year} · ${d(f.hour)}:${d(f.minute)} h';
  }

  @override
  Widget build(BuildContext context) {
    final e = envio;
    final t = e.traslado;
    final entradas = e.entradas;
    String dato(String clave) => '${entradas[clave] ?? '—'}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Cabecera del comprobante: folio a la izquierda, nivel a la derecha.
        Container(
          decoration: BoxDecoration(border: Border.all(color: Tema.tinta)),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('FOLIO', style: Tema.mayus(9.5, Tema.grisSuave)),
                    const SizedBox(height: 4),
                    Text(e.folio, style: Tema.mayus(20).copyWith(letterSpacing: 5, height: 1.2)),
                  ],
                ),
              ),
              ChipNivel(nivel: e.nivel),
            ],
          ),
        ),
        const SizedBox(height: 32),

        _Hito(
          numero: '01',
          titulo: 'Envío registrado',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (e.creado != null) Text(_fecha(e.creado!.toLocal()), style: Tema.sans()),
              if (e.nombreArreglo != null) ...[
                const SizedBox(height: 4),
                Text(e.nombreArreglo!, style: Tema.nota(Tema.tinta)),
              ],
            ],
          ),
        ),
        _Hito(
          numero: '02',
          titulo: 'Nivel de cuidado asignado',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ChipNivel.descripcionDe(e.nivel),
                style: Tema.sans(const TextStyle(height: 1.55)),
              ),
              if (e.corregidoPorReglas) ...[
                const SizedBox(height: 8),
                Text(
                  'El modelo prefería ${e.preferidoPorModelo}; las reglas lo corrigieron'
                  '${e.reglaAplicada != null ? ' (${e.reglaAplicada})' : ''}.',
                  style: Tema.nota(),
                ),
              ],
            ],
          ),
        ),
        _Hito(
          numero: '03',
          titulo: 'Ruta y clima',
          child: t != null
              ? TarjetaTraslado(traslado: t)
              : CuadriculaDatos(datos: [
                  DatoChico(Icons.route_outlined, 'Distancia', '${dato('distancia_km')} km'),
                  DatoChico(Icons.map_outlined, 'Zona', Opciones.bonito(dato('zona_destino'))),
                  DatoChico(Icons.cloud_outlined, 'Clima', '${Opciones.bonito(dato('clima'))}, ${dato('temperatura_c')} °C'),
                  DatoChico(Icons.schedule, 'Entrega', '${dato('hora_entrega').split('.').first}:00 h'),
                ]),
        ),
        _Hito(
          numero: '04',
          titulo: 'Plan de traslado',
          ultimo: true,
          child: e.plan == null
              ? Text('Sin plan registrado.', style: Tema.nota())
              : Column(
                  children: [
                    _Linea('Vehículo', e.plan!.vehiculo),
                    _Linea('Empaque', e.plan!.empaque),
                    _Linea('Tiempo estimado', '${e.plan!.minutos} min'),
                    _Linea('Costo extra', formatoPrecio(e.plan!.costoExtraMxn)),
                    _Linea('Indicación', e.plan!.indicacion, ultima: true),
                  ],
                ),
        ),

        const SizedBox(height: 12),
        Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Tema.borde), bottom: BorderSide(color: Tema.borde)),
          ),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 18),
            title: Text('DETALLE DEL MODELO', style: Tema.mayus(11.5)),
            subtitle: Text('Probabilidades y datos que recibió', style: Tema.nota().copyWith(fontSize: 12)),
            children: [
              for (final o in e.ranking)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: BarraConfianza(
                    etiqueta: ChipNivel.nombreDe(o.nivel),
                    valor: o.confianza,
                    color: ChipNivel.colorDe(o.nivel),
                    tachado: e.descartados.any((d) => d.nivel == o.nivel),
                  ),
                ),
              const SizedBox(height: 14),
              for (final par in entradas.entries)
                _Linea(par.key, '${par.value}', ultima: par.key == entradas.keys.last),
            ],
          ),
        ),
        const SizedBox(height: 26),
        OutlinedButton(onPressed: alNuevaBusqueda, child: const Text('RASTREAR OTRO FOLIO')),
      ],
    );
  }
}

/// Paso de la línea de tiempo: marcador cuadrado + línea vertical fina a la
/// izquierda; número, título y contenido a la derecha.
class _Hito extends StatelessWidget {
  final String numero;
  final String titulo;
  final Widget child;
  final bool ultimo;

  const _Hito({required this.numero, required this.titulo, required this.child, this.ultimo = false});

  @override
  Widget build(BuildContext context) {
    // La línea es el borde izquierdo del contenido (sin IntrinsicHeight, que
    // no funciona con widgets que usan LayoutBuilder).
    return Stack(
      children: [
        Container(
          margin: const EdgeInsets.only(left: 4),
          padding: EdgeInsets.only(left: 26, bottom: ultimo ? 12 : 30),
          decoration: BoxDecoration(
            border: ultimo ? null : const Border(left: BorderSide(color: Tema.borde)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(numero, style: Tema.mayus(10, Tema.grisSuave)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(titulo.toUpperCase(), style: Tema.mayus(12))),
                ],
              ),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
        Positioned(
          left: 0,
          top: 5,
          child: Container(width: 9, height: 9, color: Tema.tinta),
        ),
      ],
    );
  }
}

/// Fila "etiqueta ........ valor" con línea fina inferior.
class _Linea extends StatelessWidget {
  final String titulo;
  final String valor;
  final bool ultima;

  const _Linea(this.titulo, this.valor, {this.ultima = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: ultima ? null : const Border(bottom: BorderSide(color: Tema.borde)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(titulo, style: Tema.sans(const TextStyle(color: Tema.gris, fontSize: 13.5))),
          ),
          Expanded(
            child: Text(valor, textAlign: TextAlign.end, style: Tema.sans(const TextStyle(fontSize: 13.5))),
          ),
        ],
      ),
    );
  }
}
