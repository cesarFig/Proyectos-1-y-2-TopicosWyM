import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/arreglo.dart';
import '../models/traslado.dart';
import '../services/api_service.dart';
import '../services/ubicacion_service.dart';
import '../theme.dart';
import '../widgets/estados.dart';
import '../widgets/imagen_arreglo.dart';
import '../widgets/marca.dart';
import '../widgets/tarjeta_traslado.dart';
import 'resultado_screen.dart';

/// El usuario solo elige el arreglo (flores, tallos, florero, agua) y escribe
/// la dirección del cliente. Lo demás se calcula:
///   - altura, ancho aproximado, peso y valor → GET /api/estimar/
///   - distancia (desde la ubicación actual), zona, clima, temperatura y hora
///     de entrega (hoy) → POST /api/traslado/ y /api/recomendar/
class FormularioScreen extends StatefulWidget {
  final Arreglo? arreglo;

  const FormularioScreen({super.key, this.arreglo});

  @override
  State<FormularioScreen> createState() => _FormularioScreenState();
}

class _FormularioScreenState extends State<FormularioScreen> {
  final _form = GlobalKey<FormState>();
  final _tallos = TextEditingController();
  final _direccion = TextEditingController();

  // Composición del arreglo.
  late String _tipo;
  late String _principal;
  late String _secundaria;
  late bool _vidrio;
  late bool _agua;

  // Medidas calculadas (o las del catálogo mientras no se modifique nada).
  Medidas? _medidas;
  bool _medidasDelCatalogo = false;
  bool _calculandoMedidas = false;
  String? _errorMedidas;
  Timer? _espera;

  // Origen del traslado: la ubicación en tiempo real del dispositivo.
  bool _buscandoUbicacion = false;
  Origen? _origen;
  String _mensajeUbicacion = '';
  StreamSubscription<Origen>? _seguimiento;

  // Vista previa de ruta y clima.
  Traslado? _traslado;
  bool _calculandoTraslado = false;

  bool _enviando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final a = widget.arreglo;
    _tipo = a?.tipoArreglo ?? 'ramo';
    _principal = a?.florPrincipal ?? 'rosa';
    _secundaria = a?.florSecundaria ?? 'ninguna';
    _vidrio = a?.floreroVidrio ?? false;
    _agua = a?.incluyeAgua ?? false;
    _tallos.text = '${a?.numTallos ?? 12}';
    if (a != null) {
      _medidas = Medidas(
        alturaCm: a.alturaCm,
        anchoCm: a.anchoCm,
        pesoKg: a.pesoKg,
        valorMxn: a.precioMxn,
      );
      _medidasDelCatalogo = true;
    } else {
      _calcularMedidas();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _pedirUbicacion());
  }

  @override
  void dispose() {
    _espera?.cancel();
    _seguimiento?.cancel();
    _tallos.dispose();
    _direccion.dispose();
    super.dispose();
  }

  int? get _numTallos => int.tryParse(_tallos.text.trim());

  Map<String, dynamic> _composicion() => {
        'tipo_arreglo': _tipo,
        'flor_principal': _principal,
        'flor_secundaria': _secundaria,
        'num_tallos': _numTallos ?? 0,
        'florero_vidrio': _vidrio ? 1 : 0,
        'incluye_agua': _agua ? 1 : 0,
      };

  /// Cualquier cambio en la composición recalcula las medidas (con pausa).
  void _cambio(VoidCallback aplicar) {
    setState(() {
      aplicar();
      _medidasDelCatalogo = false;
    });
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 300), _calcularMedidas);
  }

  Future<void> _calcularMedidas() async {
    final tallos = _numTallos;
    if (tallos == null || tallos < 1 || tallos > 500) {
      setState(() => _errorMedidas = 'Escribe un número de tallos entre 1 y 500.');
      return;
    }
    setState(() {
      _calculandoMedidas = true;
      _errorMedidas = null;
    });
    try {
      final medidas = await context.read<ApiService>().estimar(_composicion());
      if (mounted) setState(() => _medidas = medidas);
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorMedidas = e.mensaje);
    } finally {
      if (mounted) setState(() => _calculandoMedidas = false);
    }
  }

  /// Pide permiso y una primera posición; después sigue el GPS en vivo para
  /// que cada cálculo salga desde donde está el dispositivo en ese momento.
  Future<void> _pedirUbicacion() async {
    final servicio = context.read<UbicacionService>();
    await _seguimiento?.cancel();
    if (!mounted) return;
    setState(() {
      _buscandoUbicacion = true;
      _mensajeUbicacion = 'Obteniendo tu ubicación en tiempo real…';
    });
    final resultado = await servicio.obtener();
    if (!mounted) return;
    setState(() {
      _buscandoUbicacion = false;
      _traslado = null; // el origen cambió: la vista previa ya no aplica
      if (resultado.origen != null) {
        _actualizarOrigen(resultado.origen!);
      } else {
        _origen = null;
        _mensajeUbicacion = '${resultado.mensaje} Usaremos tu ubicación aproximada por internet.';
      }
    });
    if (resultado.origen == null) return;
    _seguimiento = servicio.seguir().listen(
      (origen) {
        if (!mounted) return;
        setState(() {
          _actualizarOrigen(origen);
          _traslado = null; // te moviste: hay que recalcular la ruta
        });
      },
      onError: (_) {
        // Se perdió la señal: se conserva la última posición conocida.
      },
    );
  }

  void _actualizarOrigen(Origen origen) {
    final ahora = DateTime.now();
    String d(int n) => n.toString().padLeft(2, '0');
    _origen = origen;
    _mensajeUbicacion = '${origen.lat.toStringAsFixed(4)}, ${origen.lon.toStringAsFixed(4)} · '
        'actualizada ${d(ahora.hour)}:${d(ahora.minute)}:${d(ahora.second)}';
  }

  Future<void> _calcularTraslado() async {
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _calculandoTraslado = true);
    try {
      final traslado = await context
          .read<ApiService>()
          .calcularTraslado(_direccion.text.trim(), origen: _origen);
      if (mounted) setState(() => _traslado = traslado);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _calculandoTraslado = false);
    }
  }

  Future<void> _enviar() async {
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    if (_medidas == null) {
      setState(() => _error = _errorMedidas ?? 'Espera a que se calculen las medidas.');
      return;
    }
    setState(() => _enviando = true);
    try {
      final cuerpo = {
        ..._composicion(),
        ..._medidas!.toJson(),
        'direccion': _direccion.text.trim(),
        'origen': ?_origen?.toJson(),
      };
      final r = await context
          .read<ApiService>()
          .recomendar(cuerpo, arregloId: widget.arreglo?.id);
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResultadoScreen(recomendacion: r)));
    } on ApiException catch (e) {
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.arreglo;
    final ocupado = _enviando || _calculandoTraslado;
    return Scaffold(
      appBar: AppBar(title: Text(a == null ? 'DISEÑA TU ARREGLO' : 'PROGRAMAR ENVÍO')),
      body: AbsorbPointer(
        absorbing: _enviando,
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
            children: [
              if (a != null) ...[
                Row(
                  children: [
                    SizedBox(
                      width: 64,
                      height: 80,
                      child: ImagenArreglo(
                        url: a.imagenUrl,
                        florPrincipal: a.florPrincipal,
                        compacta: true,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.nombre.toUpperCase(), style: Tema.mayus(13).copyWith(height: 1.5)),
                          const SizedBox(height: 4),
                          Text(formatoPrecio(a.precioMxn), style: Tema.mayus(11, Tema.grisSuave)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Del catálogo. Si cambias algo, se recalcula.', style: Tema.nota()),
              ],

              // ---------------- Arreglo ----------------
              _titulo('1', 'Tu arreglo', 'Flores, tallos y presentación'),
              const EtiquetaCampo('Tipo de arreglo'),
              GrupoOpciones(
                opciones: Opciones.tiposArreglo,
                valor: _tipo,
                texto: Opciones.bonito,
                onCambio: (v) => _cambio(() => _tipo = v),
              ),
              const SizedBox(height: 22),
              const EtiquetaCampo('Flor principal'),
              GrupoOpciones(
                opciones: Opciones.floresPrincipales,
                valor: _principal,
                texto: Opciones.bonito,
                onCambio: (v) => _cambio(() => _principal = v),
              ),
              const SizedBox(height: 22),
              const EtiquetaCampo('Flor secundaria'),
              GrupoOpciones(
                opciones: Opciones.floresSecundarias,
                valor: _secundaria,
                texto: Opciones.bonito,
                onCambio: (v) => _cambio(() => _secundaria = v),
              ),
              const SizedBox(height: 22),
              const EtiquetaCampo('Número de tallos'),
              Align(
                alignment: Alignment.centerLeft,
                child: SelectorCantidad(
                  controlador: _tallos,
                  onCambio: () => _cambio(() {}),
                  validador: (t) {
                    final n = int.tryParse((t ?? '').trim());
                    if (n == null || n < 1 || n > 500) return '';
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 6),
              Text('Mantén presionado − o + para avanzar de 10 en 10.', style: Tema.nota().copyWith(fontSize: 12.5)),
              const SizedBox(height: 22),
              const EtiquetaCampo('Presentación'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  CajaOpcion(
                    texto: _vidrio ? '✓  Florero de vidrio' : 'Florero de vidrio',
                    seleccionada: _vidrio,
                    onTap: () => _cambio(() => _vidrio = !_vidrio),
                  ),
                  CajaOpcion(
                    texto: _agua ? '✓  Incluye agua' : 'Incluye agua',
                    seleccionada: _agua,
                    onTap: () => _cambio(() => _agua = !_agua),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              _panelMedidas(),

              // ---------------- Traslado ----------------
              _titulo('2', 'La entrega', 'A dónde va y desde dónde sale'),
              const EtiquetaCampo('Dirección del cliente'),
              TextFormField(
                controller: _direccion,
                minLines: 1,
                maxLines: 3,
                textInputAction: TextInputAction.done,
                keyboardType: TextInputType.streetAddress,
                decoration: const InputDecoration(
                  hintText: 'Calle y número, colonia, ciudad',
                  prefixIcon: Icon(Icons.place_outlined),
                ),
                onChanged: (_) {
                  if (_traslado != null) setState(() => _traslado = null);
                },
                validator: (t) => (t ?? '').trim().length < 5
                    ? 'Escribe la dirección (calle, número, colonia, ciudad)'
                    : null,
              ),
              const SizedBox(height: 14),
              _PanelOrigen(
                buscando: _buscandoUbicacion,
                enVivo: _origen != null,
                mensaje: _mensajeUbicacion,
                alActualizar: _buscandoUbicacion ? null : _pedirUbicacion,
              ),
              const SizedBox(height: 10),
              Text(
                'La distancia, la zona, el clima y la hora de entrega (hoy) se '
                'calculan solos con la dirección.',
                style: Tema.nota(),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: ocupado ? null : _calcularTraslado,
                icon: _calculandoTraslado
                    ? const SizedBox(
                        width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.route_outlined),
                label: Text(_calculandoTraslado ? 'BUSCANDO LA DIRECCIÓN…' : 'VER RUTA Y CLIMA'),
              ),
              if (_traslado != null) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: TarjetaTraslado(traslado: _traslado!),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (_error != null) ...[AvisoError(mensaje: _error!), const SizedBox(height: 12)],
              FilledButton.icon(
                onPressed: ocupado ? null : _enviar,
                icon: _enviando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.psychology_outlined),
                label: Text(_enviando ? 'CALCULANDO…' : 'RECOMENDAR NIVEL DE CUIDADO'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panelMedidas() {
    final gris = Tema.nota().copyWith(fontSize: 12.5);
    return Container(
      color: Tema.niebla,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('MEDIDAS Y VALOR', style: Tema.mayus(10.5)),
                const Spacer(),
                if (_calculandoMedidas)
                  const SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ),
            const SizedBox(height: 10),
            if (_medidas != null) TarjetaMedidas(medidas: _medidas!),
            if (_medidas == null && !_calculandoMedidas && _errorMedidas == null)
              const Text('Calculando…'),
            if (_errorMedidas != null) ...[
              const SizedBox(height: 8),
              AvisoError(mensaje: _errorMedidas!),
            ],
            const SizedBox(height: 8),
            Text(
              _medidasDelCatalogo
                  ? 'Medidas y precio del catálogo.'
                  : 'Calculadas con la flor, los tallos, el florero y el agua. El ancho es aproximado.',
              style: gris,
            ),
          ],
        ),
      ),
    );
  }

  /// Encabezado de paso: línea fina, número y título en mayúsculas espaciadas.
  Widget _titulo(String numero, String texto, String subtitulo) => Padding(
        padding: const EdgeInsets.only(top: 30, bottom: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(),
            const SizedBox(height: 24),
            Text('PASO $numero', style: Tema.mayus(10, Tema.grisSuave)),
            const SizedBox(height: 6),
            Text(texto.toUpperCase(), style: Tema.mayus(18)),
            const SizedBox(height: 4),
            Text(subtitulo, style: Tema.nota()),
          ],
        ),
      );
}

/// Origen del traslado: la ubicación en tiempo real del dispositivo.
/// Muestra un punto «en vivo», las coordenadas y la hora de la última
/// actualización; si no hay GPS, avisa que se usará la ubicación aproximada.
class _PanelOrigen extends StatelessWidget {
  final bool buscando;
  final bool enVivo;
  final String mensaje;
  final VoidCallback? alActualizar;

  const _PanelOrigen({
    required this.buscando,
    required this.enVivo,
    required this.mensaje,
    required this.alActualizar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      color: Tema.humo,
      child: Row(
        children: [
          if (buscando)
            const SizedBox(width: 10, height: 10, child: CircularProgressIndicator(strokeWidth: 1.5))
          else
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: enVivo ? const Color(0xFF3D6B45) : Tema.grisSuave,
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  enVivo ? 'SALE DE TU UBICACIÓN EN TIEMPO REAL' : 'SALE DE TU UBICACIÓN APROXIMADA',
                  style: Tema.mayus(9.5),
                ),
                const SizedBox(height: 3),
                Text(mensaje, style: Tema.nota().copyWith(fontSize: 12.5)),
              ],
            ),
          ),
          TextButton(
            onPressed: alActualizar,
            child: Text(enVivo ? 'ACTUALIZAR' : 'ACTIVAR GPS'),
          ),
        ],
      ),
    );
  }
}
