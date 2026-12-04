import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/arreglo.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../widgets/estados.dart';
import '../widgets/marca.dart';
import '../widgets/tarjeta_arreglo.dart';
import 'detalle_screen.dart';
import 'formulario_screen.dart';

/// Pestaña de catálogo con aire de boutique: franja de anuncio, logotipo
/// centrado, menú de categorías en mayúsculas, buscador y cuadrícula de
/// productos sobre fondo gris (GET /traslados/api/arreglos/?q=).
class CatalogoScreen extends StatefulWidget {
  const CatalogoScreen({super.key});

  @override
  State<CatalogoScreen> createState() => _CatalogoScreenState();
}

class _CatalogoScreenState extends State<CatalogoScreen> {
  final _busqueda = TextEditingController();
  Timer? _espera;
  late Future<List<Arreglo>> _arreglos;
  String _urlCargada = '';
  String? _tipo; // null = todos

  /// El buscador vive detrás de la lupa del encabezado.
  bool _buscando = false;
  final _foco = FocusNode();

  @override
  void initState() {
    super.initState();
    _pedir();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Si se cambió la URL en Ajustes, se recarga el catálogo.
    final url = Provider.of<Config>(context).baseUrl;
    if (url != _urlCargada) _pedir();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _busqueda.dispose();
    _foco.dispose();
    super.dispose();
  }

  /// Abre o cierra el panel de búsqueda; al cerrarlo se limpia la búsqueda.
  void _alternarBusqueda() {
    setState(() => _buscando = !_buscando);
    if (_buscando) {
      Future.delayed(const Duration(milliseconds: 260), () {
        if (mounted && _buscando) _foco.requestFocus();
      });
    } else {
      _foco.unfocus();
      if (_busqueda.text.isNotEmpty) {
        _busqueda.clear();
        _cargar();
      }
    }
  }

  void _buscarSugerencia(String texto) {
    _busqueda.value = TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
    _cargar();
  }

  /// Lanza la petición sin redibujar (sirve en initState/didChangeDependencies).
  void _pedir() {
    final api = context.read<ApiService>();
    _urlCargada = api.config.baseUrl;
    _arreglos = api.listarArreglos(q: _busqueda.text);
  }

  void _cargar() => setState(_pedir);

  /// Espera 400 ms después de la última tecla para no saturar al servidor.
  void _alEscribir(String _) {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 400), _cargar);
  }

  void _abrir(Widget pantalla) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => pantalla));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: Tema.tinta,
          onRefresh: () async {
            _cargar();
            await _arreglos.catchError((_) => <Arreglo>[]);
          },
          child: FutureBuilder<List<Arreglo>>(
            future: _arreglos,
            builder: (context, snapshot) {
              final listos = snapshot.connectionState == ConnectionState.done && !snapshot.hasError;
              final todos = listos ? (snapshot.data ?? <Arreglo>[]) : <Arreglo>[];
              final tipos = {for (final a in todos) a.tipoArreglo}.toList()..sort();
              final visibles =
                  _tipo == null ? todos : todos.where((a) => a.tipoArreglo == _tipo).toList();

              return CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  const SliverToBoxAdapter(
                    child: BarraAnuncio(texto: 'Entregas el mismo día · Cuidado a la medida de cada flor'),
                  ),
                  SliverToBoxAdapter(
                    child: _Encabezado(
                      tipos: tipos,
                      elegido: _tipo,
                      alElegir: (t) => setState(() => _tipo = t),
                      buscando: _buscando,
                      alAlternarBusqueda: _alternarBusqueda,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: _buscando
                          ? _PanelBusqueda(
                              busqueda: _busqueda,
                              foco: _foco,
                              alEscribir: _alEscribir,
                              alBuscar: _cargar,
                              alSugerir: _buscarSugerencia,
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                  ),
                  if (!listos && snapshot.connectionState != ConnectionState.done)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: VistaCarga(mensaje: 'Cargando catálogo…'),
                    )
                  else if (snapshot.hasError)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: VistaError(mensaje: '${snapshot.error}', onReintentar: _cargar),
                    )
                  else ...[
                    SliverToBoxAdapter(
                      child: Container(
                        color: Tema.niebla,
                        padding: const EdgeInsets.fromLTRB(20, 36, 20, 24),
                        child: _busqueda.text.trim().isNotEmpty
                            ? TituloSeccion(
                                'Resultados',
                                subtitulo: '“${_busqueda.text.trim()}” · ${visibles.length} '
                                    '${visibles.length == 1 ? 'pieza' : 'piezas'}',
                              )
                            : TituloSeccion(
                                _tipo == null ? 'Nuestros arreglos' : Opciones.bonito(_tipo!),
                                subtitulo: '${visibles.length} piezas hechas a mano en nuestro taller',
                              ),
                      ),
                    ),
                    if (visibles.isEmpty)
                      const SliverToBoxAdapter(
                        child: ColoredBox(
                          color: Tema.niebla,
                          child: Padding(
                            padding: EdgeInsets.only(bottom: 40),
                            child: VistaVacia(
                              icono: Icons.search_off,
                              titulo: 'Sin resultados',
                              mensaje: 'No hay arreglos que coincidan con tu búsqueda.',
                            ),
                          ),
                        ),
                      )
                    else
                      DecoratedSliver(
                        decoration: const BoxDecoration(color: Tema.niebla),
                        sliver: SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
                          sliver: SliverGrid.builder(
                            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 260,
                              childAspectRatio: 0.56,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 26,
                            ),
                            itemCount: visibles.length,
                            itemBuilder: (context, i) => TarjetaArreglo(
                              arreglo: visibles[i],
                              onTap: () => _abrir(DetalleScreen(arregloId: visibles[i].id)),
                            ),
                          ),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: _Personalizado(onTap: () => _abrir(const FormularioScreen())),
                    ),
                    const SliverToBoxAdapter(child: _Pie()),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Logotipo centrado con la lupa a la derecha y menú de categorías
/// (TODOS · RAMO · CAJA …).
class _Encabezado extends StatelessWidget {
  final List<String> tipos;
  final String? elegido;
  final ValueChanged<String?> alElegir;
  final bool buscando;
  final VoidCallback alAlternarBusqueda;

  const _Encabezado({
    required this.tipos,
    required this.elegido,
    required this.alElegir,
    required this.buscando,
    required this.alAlternarBusqueda,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Tema.borde))),
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        children: [
          // Tres columnas: hueco del mismo ancho que la lupa | logotipo | lupa.
          // Así el logotipo queda centrado y nunca se encima con el ícono.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                const SizedBox(width: 44),
                const Expanded(
                  child: Center(
                    child: FittedBox(fit: BoxFit.scaleDown, child: Logotipo()),
                  ),
                ),
                SizedBox(
                  width: 44,
                  child: _IconoLupa(abierto: buscando, onTap: alAlternarBusqueda),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _Enlace('TODOS', elegido == null, () => alElegir(null)),
                for (final t in tipos)
                  _Enlace(Opciones.bonito(t).toUpperCase(), elegido == t, () => alElegir(t)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Enlace del menú: subrayado cuando está activo.
class _Enlace extends StatelessWidget {
  final String texto;
  final bool activo;
  final VoidCallback onTap;

  const _Enlace(this.texto, this.activo, this.onTap);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: activo ? Tema.tinta : Colors.transparent, width: 1.2),
          ),
        ),
        child: Text(texto, style: Tema.mayus(11.5, activo ? Tema.tinta : Tema.gris)),
      ),
    );
  }
}

/// Lupa del encabezado (sin tooltip): se vuelve una X cuando el panel está abierto.
class _IconoLupa extends StatelessWidget {
  final bool abierto;
  final VoidCallback onTap;

  const _IconoLupa({required this.abierto, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: abierto ? 'Cerrar búsqueda' : 'Buscar',
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (hijo, animacion) => RotationTransition(
              turns: Tween(begin: 0.85, end: 1.0).animate(animacion),
              child: FadeTransition(opacity: animacion, child: hijo),
            ),
            child: Icon(
              abierto ? Icons.close : Icons.search,
              key: ValueKey(abierto),
              size: 22,
              color: Tema.tinta,
            ),
          ),
        ),
      ),
    );
  }
}

/// Panel que se despliega bajo el encabezado: campo grande de una sola línea
/// (solo subrayado) y sugerencias de flores como enlaces.
class _PanelBusqueda extends StatelessWidget {
  static const _sugerencias = ['Rosa', 'Orquídea', 'Girasol', 'Hortensia', 'Tulipán', 'Caja'];

  final TextEditingController busqueda;
  final FocusNode foco;
  final ValueChanged<String> alEscribir;
  final VoidCallback alBuscar;
  final ValueChanged<String> alSugerir;

  const _PanelBusqueda({
    required this.busqueda,
    required this.foco,
    required this.alEscribir,
    required this.alBuscar,
    required this.alSugerir,
  });

  @override
  Widget build(BuildContext context) {
    const linea = UnderlineInputBorder(borderSide: BorderSide(color: Tema.borde));
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Tema.blanco,
        border: Border(bottom: BorderSide(color: Tema.borde)),
      ),
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('¿QUÉ FLOR BUSCAS?', style: Tema.mayus(10, Tema.grisSuave)),
          TextField(
            controller: busqueda,
            focusNode: foco,
            onChanged: alEscribir,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => alBuscar(),
            style: Tema.serif(null, 22),
            cursorColor: Tema.tinta,
            cursorWidth: 1.2,
            decoration: const InputDecoration(
              hintText: 'Escribe un nombre o una flor',
              filled: false,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 12),
              border: linea,
              enabledBorder: linea,
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Tema.tinta)),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 18,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Sugerencias:', style: Tema.nota()),
              for (final s in _sugerencias)
                InkWell(
                  onTap: () => alSugerir(s.toLowerCase()
                      .replaceAll('í', 'i')
                      .replaceAll('á', 'a')),
                  child: Text(
                    s.toUpperCase(),
                    style: Tema.mayus(10.5).copyWith(
                      decoration: TextDecoration.underline,
                      decorationColor: Tema.borde,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bloque blanco que invita a diseñar un arreglo, con botón negro centrado.
class _Personalizado extends StatelessWidget {
  final VoidCallback onTap;

  const _Personalizado({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 44, 28, 44),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Tema.borde))),
      child: Column(
        children: [
          const TituloSeccion(
            'Diseña tu arreglo',
            subtitulo: 'Elige las flores, los tallos y la presentación. Las medidas y el '
                'precio se calculan solos, y te decimos cómo debe viajar.',
          ),
          const SizedBox(height: 24),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: FilledButton(onPressed: onTap, child: const Text('EMPEZAR')),
          ),
        ],
      ),
    );
  }
}

/// Pie de página sencillo, al estilo de la referencia.
class _Pie extends StatelessWidget {
  const _Pie();

  @override
  Widget build(BuildContext context) {
    Widget columna(String titulo, List<String> lineas) => Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: Tema.mayus(11)),
              const SizedBox(height: 10),
              for (final l in lineas)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(l, style: Tema.sans(const TextStyle(fontSize: 13, color: Tema.gris))),
                ),
            ],
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 36, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          columna('CUIDADO EN TRASLADO', [
            'Estándar: moto con caja',
            'Frágil: camioneta con clima',
            'Especial: camioneta dedicada y entrega en mano',
          ]),
          columna('TU ENVÍO', ['Rastrea tu folio en la pestaña Rastrear', 'Entrega el mismo día, de 7 a 21 h']),
          const Divider(),
          const SizedBox(height: 16),
          Text('© ${DateTime.now().year} · FLORISTERÍA', style: Tema.mayus(9.5, Tema.grisSuave)),
        ],
      ),
    );
  }
}
