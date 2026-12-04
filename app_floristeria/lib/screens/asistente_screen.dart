import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/arreglo.dart';
import '../models/asistente.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../widgets/chip_nivel.dart';
import '../widgets/tarjeta_arreglo.dart';
import 'consulta_folio_screen.dart';
import 'detalle_screen.dart';
import 'formulario_screen.dart';

/// Chat del comprador (Proyecto 2).
///
/// Solo habla con `POST /traslados/api/asistente/` a través de ApiService:
/// el .joblib del asistente vive en el servidor, no en la app. Las acciones
/// que devuelve el bot abren las pantallas «normales» (rastreo, detalle,
/// programar envío), así el chat y el resto de la app son un solo producto.
class AsistenteScreen extends StatefulWidget {
  const AsistenteScreen({super.key});

  @override
  State<AsistenteScreen> createState() => _AsistenteScreenState();
}

class _AsistenteScreenState extends State<AsistenteScreen> {
  static const _sugerenciasIniciales = [
    '¿Qué arreglos tienen con orquídeas?',
    '¿Dónde está mi pedido?',
    '¿Por qué mi envío salió frágil?',
    '¿A qué hora entregan?',
  ];

  final _texto = TextEditingController();
  final _scroll = ScrollController();
  final _mensajes = <MensajeChat>[];
  bool _esperando = false;

  /// Último folio de la conversación: se manda como contexto al backend.
  String? _folioContexto;

  @override
  void dispose() {
    _texto.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _enviar([String? textoDirecto]) async {
    final texto = (textoDirecto ?? _texto.text).trim();
    if (texto.isEmpty || _esperando) return;
    setState(() {
      _mensajes.add(MensajeChat.comprador(texto));
      _texto.clear();
      _esperando = true;
    });
    _bajar();
    try {
      final r = await context
          .read<ApiService>()
          .preguntarAsistente(texto, folioContexto: _folioContexto);
      if (!mounted) return;
      setState(() {
        _mensajes.add(MensajeChat.asistente(r));
        if (r.folio != null) _folioContexto = r.folio;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _mensajes.add(MensajeChat.error(e.mensaje, reintentar: texto)));
    } finally {
      if (mounted) setState(() => _esperando = false);
      _bajar();
    }
  }

  void _reintentar(MensajeChat fallido) {
    setState(() {
      _mensajes.remove(fallido);
      // Quita también la burbuja del comprador para no duplicarla.
      final i = _mensajes.lastIndexWhere((m) => m.delComprador && m.texto == fallido.reintentar);
      if (i >= 0) _mensajes.removeAt(i);
    });
    _enviar(fallido.reintentar);
  }

  void _reiniciar() {
    setState(() {
      _mensajes.clear();
      _folioContexto = null;
    });
  }

  void _bajar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _abrir(Widget pantalla) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => pantalla));
  }

  void _ejecutar(AccionAsistente accion, RespuestaAsistente r) {
    switch (accion.tipo) {
      case 'ver_folio':
        _abrir(ConsultaFolioScreen(folioInicial: accion.folio ?? r.folio));
      case 'abrir_rastreo':
        _abrir(const ConsultaFolioScreen());
      case 'programar_envio':
        final arreglo = r.arreglos.where((a) => a.id == accion.arregloId).firstOrNull;
        if (arreglo != null) {
          _abrir(FormularioScreen(arreglo: arreglo));
        } else if (accion.arregloId != null) {
          _abrir(DetalleScreen(arregloId: accion.arregloId!));
        }
      case 'disenar_arreglo':
        _abrir(const FormularioScreen());
    }
  }

  @override
  Widget build(BuildContext context) {
    final puedeRegresar = Navigator.of(context).canPop();
    return Scaffold(
      appBar: puedeRegresar ? AppBar(title: const Text('ASISTENTE')) : null,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _Encabezado(conversando: _mensajes.isNotEmpty, alReiniciar: _reiniciar),
            Expanded(
              child: _mensajes.isEmpty
                  ? _Bienvenida(sugerencias: _sugerenciasIniciales, alElegir: _enviar)
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      itemCount: _mensajes.length + (_esperando ? 1 : 0),
                      itemBuilder: (context, i) {
                        if (i == _mensajes.length) return const _Escribiendo();
                        final m = _mensajes[i];
                        final ultimo = i == _mensajes.length - 1;
                        if (m.delComprador) return _BurbujaComprador(texto: m.texto);
                        if (m.respuesta == null) {
                          return _BurbujaError(texto: m.texto, alReintentar: () => _reintentar(m));
                        }
                        return _BurbujaAsistente(
                          r: m.respuesta!,
                          mostrarSugerencias: ultimo && !_esperando,
                          alSugerir: _enviar,
                          alAccion: (a) => _ejecutar(a, m.respuesta!),
                          alAbrirArreglo: (a) => _abrir(DetalleScreen(arregloId: a.id)),
                        );
                      },
                    ),
            ),
            _BarraEntrada(controlador: _texto, esperando: _esperando, alEnviar: _enviar),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Encabezado y bienvenida
// ---------------------------------------------------------------------------

class _Encabezado extends StatelessWidget {
  final bool conversando;
  final VoidCallback alReiniciar;

  const _Encabezado({required this.conversando, required this.alReiniciar});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 8, 14),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Tema.borde))),
      child: Row(
        children: [
          const SizedBox(width: 44),
          Expanded(
            child: Column(
              children: [
                Text('ASISTENTE', style: Tema.mayus(15)),
                const SizedBox(height: 2),
                Text('Responde con datos de tu envío y del catálogo',
                    textAlign: TextAlign.center, style: Tema.nota().copyWith(fontSize: 12)),
              ],
            ),
          ),
          SizedBox(
            width: 44,
            child: conversando
                ? InkWell(
                    onTap: alReiniciar,
                    child: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Icon(Icons.refresh, size: 20, color: Tema.gris),
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

class _Bienvenida extends StatelessWidget {
  final List<String> sugerencias;
  final ValueChanged<String> alElegir;

  const _Bienvenida({required this.sugerencias, required this.alElegir});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 40, 28, 24),
      children: [
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(border: Border.all(color: Tema.tinta)),
            child: const Icon(Icons.local_florist_outlined, color: Tema.tinta),
          ),
        ),
        const SizedBox(height: 22),
        Text('¿EN QUÉ TE AYUDAMOS?', textAlign: TextAlign.center, style: Tema.mayus(18)),
        const SizedBox(height: 10),
        Text(
          'Pregúntame por tu folio, por qué tu envío salió estándar, frágil o especial, '
          'nuestros arreglos, horarios, costos o cuidados de tus flores.',
          textAlign: TextAlign.center,
          style: Tema.nota(),
        ),
        const SizedBox(height: 30),
        Text('PRUEBA CON', textAlign: TextAlign.center, style: Tema.mayus(10, Tema.grisSuave)),
        const SizedBox(height: 12),
        for (final s in sugerencias)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => alElegir(s),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(border: Border.all(color: Tema.borde)),
                child: Row(
                  children: [
                    Expanded(child: Text(s, style: Tema.sans(const TextStyle(fontSize: 14)))),
                    const Icon(Icons.arrow_forward, size: 16, color: Tema.gris),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 18),
        Text(
          'El nivel de cuidado lo decide el recomendador; el asistente lo explica '
          'y te lleva a la pantalla donde se calcula.',
          textAlign: TextAlign.center,
          style: Tema.nota(Tema.grisSuave).copyWith(fontSize: 12),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Burbujas
// ---------------------------------------------------------------------------

class _BurbujaComprador extends StatelessWidget {
  final String texto;

  const _BurbujaComprador({required this.texto});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
        child: Container(
          margin: const EdgeInsets.only(bottom: 14, left: 40),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: Tema.tinta,
          child: Text(texto, style: Tema.sans(const TextStyle(color: Colors.white, fontSize: 14.5, height: 1.45))),
        ),
      ),
    );
  }
}

class _BurbujaAsistente extends StatelessWidget {
  final RespuestaAsistente r;
  final bool mostrarSugerencias;
  final ValueChanged<String> alSugerir;
  final ValueChanged<AccionAsistente> alAccion;
  final ValueChanged<Arreglo> alAbrirArreglo;

  const _BurbujaAsistente({
    required this.r,
    required this.mostrarSugerencias,
    required this.alSugerir,
    required this.alAccion,
    required this.alAbrirArreglo,
  });

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width * 0.86;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: ancho),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                color: Tema.blanco,
                border: Border.all(color: Tema.borde),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.respuesta, style: Tema.sans(const TextStyle(fontSize: 14.5, height: 1.6))),
                  if (r.envio != null) ...[
                    const SizedBox(height: 14),
                    _TarjetaEnvio(envio: r.envio!),
                  ],
                  if (r.fuentes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Fuente: ${r.fuentes.map((f) => f.titulo).join(' · ')}',
                      style: Tema.nota(Tema.grisSuave).copyWith(fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${r.etiquetaIntencion.toUpperCase()} · ${(r.confianza * 100).round()} %',
            style: Tema.mayus(9, Tema.grisSuave),
          ),
          if (r.arreglos.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 238,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: r.arreglos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, i) => SizedBox(
                  width: 140,
                  child: TarjetaArreglo(
                    arreglo: r.arreglos[i],
                    onTap: () => alAbrirArreglo(r.arreglos[i]),
                  ),
                ),
              ),
            ),
          ],
          if (r.acciones.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in r.acciones)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      textStyle: Tema.mayus(10.5),
                    ),
                    onPressed: () => alAccion(a),
                    child: Text(a.etiqueta.toUpperCase()),
                  ),
              ],
            ),
          ],
          if (mostrarSugerencias && r.sugerencias.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in r.sugerencias)
                  InkWell(
                    onTap: () => alSugerir(s),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      color: Tema.niebla,
                      child: Text(s, style: Tema.sans(const TextStyle(fontSize: 13))),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Tarjeta compacta del envío encontrado por folio.
class _TarjetaEnvio extends StatelessWidget {
  final EnvioResumen envio;

  const _TarjetaEnvio({required this.envio});

  @override
  Widget build(BuildContext context) {
    Widget fila(String titulo, String valor) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 86,
                child: Text(titulo, style: Tema.sans(const TextStyle(color: Tema.gris, fontSize: 12.5))),
              ),
              Expanded(child: Text(valor, style: Tema.sans(const TextStyle(fontSize: 12.5)))),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.all(12),
      color: Tema.humo,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('FOLIO ', style: Tema.mayus(9, Tema.grisSuave)),
              Text(envio.folio, style: Tema.mayus(12).copyWith(letterSpacing: 3)),
              const Spacer(),
              ChipNivel(nivel: envio.nivel),
            ],
          ),
          if (envio.arreglo != null) fila('Arreglo', envio.arreglo!),
          if (envio.vehiculo != null) fila('Vehículo', envio.vehiculo!),
          if (envio.minutos != null) fila('Tiempo', '${envio.minutos} min'),
          if (envio.distanciaKm != null) fila('Distancia', '${envio.distanciaKm!.toStringAsFixed(1)} km'),
          if (envio.corregidoPorReglas) fila('Reglas', 'Corrigieron la sugerencia del modelo'),
        ],
      ),
    );
  }
}

class _BurbujaError extends StatelessWidget {
  final String texto;
  final VoidCallback alReintentar;

  const _BurbujaError({required this.texto, required this.alReintentar});

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        decoration: BoxDecoration(
          color: error.withValues(alpha: 0.05),
          border: Border(left: BorderSide(color: error, width: 2)),
        ),
        child: Row(
          children: [
            Expanded(child: Text(texto, style: Tema.sans(TextStyle(color: error, fontSize: 13.5, height: 1.45)))),
            TextButton(onPressed: alReintentar, child: const Text('REINTENTAR')),
          ],
        ),
      ),
    );
  }
}

/// Indicador «escribiendo…»: tres cuadros que laten.
class _Escribiendo extends StatefulWidget {
  const _Escribiendo();

  @override
  State<_Escribiendo> createState() => _EscribiendoState();
}

class _EscribiendoState extends State<_Escribiendo> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 18),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(border: Border.all(color: Tema.borde)),
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Opacity(
                  opacity: 0.25 + 0.75 * (((_anim.value * 3 - i) % 3) < 1 ? 1 : 0),
                  child: Container(width: 6, height: 6, color: Tema.tinta),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Barra de entrada
// ---------------------------------------------------------------------------

class _BarraEntrada extends StatelessWidget {
  final TextEditingController controlador;
  final bool esperando;
  final Future<void> Function([String?]) alEnviar;

  const _BarraEntrada({required this.controlador, required this.esperando, required this.alEnviar});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: Tema.blanco,
        border: Border(top: BorderSide(color: Tema.borde)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controlador,
              minLines: 1,
              maxLines: 4,
              maxLength: 500,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => alEnviar(),
              style: Tema.sans(const TextStyle(fontSize: 14.5)),
              decoration: const InputDecoration(
                hintText: 'Escribe tu pregunta…',
                counterText: '',
                filled: true,
                fillColor: Tema.humo,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(color: Tema.tinta),
                ),
                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              ),
            ),
          ),
          const SizedBox(width: 10),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controlador,
            builder: (context, valor, _) {
              final activo = !esperando && valor.text.trim().isNotEmpty;
              return Semantics(
                button: true,
                label: 'Enviar',
                child: InkWell(
                  onTap: activo ? () => alEnviar() : null,
                  child: Container(
                    width: 50,
                    height: 50,
                    color: activo ? Tema.tinta : const Color(0xFFBDBDBD),
                    child: const Icon(Icons.arrow_upward, color: Colors.white, size: 20),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
