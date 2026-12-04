import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/arreglo.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../widgets/estados.dart';
import '../widgets/imagen_arreglo.dart';
import '../widgets/marca.dart';
import '../widgets/tarjeta_arreglo.dart';
import 'formulario_screen.dart';

/// Página de producto (`GET /traslados/api/arreglos/<id>/`): foto grande,
/// ficha a la derecha en pantallas anchas (debajo en el celular), barra fija
/// con el botón negro y "También te puede gustar" sobre fondo gris.
class DetalleScreen extends StatefulWidget {
  final int arregloId;

  const DetalleScreen({super.key, required this.arregloId});

  @override
  State<DetalleScreen> createState() => _DetalleScreenState();
}

class _DetalleScreenState extends State<DetalleScreen> {
  late Future<Arreglo> _arreglo;

  @override
  void initState() {
    super.initState();
    _pedir();
  }

  // Cuerpo con llaves: setState no acepta callbacks que devuelvan un Future.
  void _pedir() {
    _arreglo = context.read<ApiService>().obtenerArreglo(widget.arregloId);
  }

  void _cargar() => setState(_pedir);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Arreglo>(
      future: _arreglo,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(),
            body: const VistaCarga(mensaje: 'Cargando arreglo…'),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: VistaError(mensaje: '${snapshot.error}', onReintentar: _cargar),
          );
        }
        return _Producto(arreglo: snapshot.data!);
      },
    );
  }
}

class _Producto extends StatelessWidget {
  final Arreglo arreglo;

  const _Producto({required this.arreglo});

  void _programar(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => FormularioScreen(arreglo: arreglo)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = arreglo;
    return Scaffold(
      appBar: AppBar(
        title: Text(Opciones.bonito(a.tipoArreglo).toUpperCase()),
      ),
      body: LayoutBuilder(builder: (context, limites) {
        final ancha = limites.maxWidth >= 820;
        final foto = AspectRatio(
          aspectRatio: 4 / 5,
          child: ImagenArreglo(url: a.imagenUrl, florPrincipal: a.florPrincipal),
        );
        final ficha = _Ficha(arreglo: a);
        return ListView(
          children: [
            if (ancha)
              Padding(
                padding: const EdgeInsets.fromLTRB(40, 32, 40, 40),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: foto),
                    const SizedBox(width: 48),
                    Expanded(flex: 5, child: ficha),
                  ],
                ),
              )
            else ...[
              foto,
              Padding(padding: const EdgeInsets.fromLTRB(24, 28, 24, 36), child: ficha),
            ],
            _Relacionados(actual: a.id),
          ],
        );
      }),
      bottomNavigationBar: _BarraCompra(arreglo: a, onTap: () => _programar(context)),
    );
  }
}

/// Columna de información: título, precio, línea, opciones y descripción.
class _Ficha extends StatelessWidget {
  final Arreglo arreglo;

  const _Ficha({required this.arreglo});

  @override
  Widget build(BuildContext context) {
    final a = arreglo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(a.nombre.toUpperCase(), style: Tema.mayus(20).copyWith(height: 1.55)),
        const SizedBox(height: 10),
        Text(formatoPrecio(a.precioMxn), style: Tema.mayus(14, Tema.gris)),
        const SizedBox(height: 22),
        const Divider(),
        const SizedBox(height: 22),
        const EtiquetaCampo('Composición'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            CajaOpcion(texto: Opciones.bonito(a.florPrincipal), seleccionada: true),
            if (a.florSecundaria != 'ninguna')
              CajaOpcion(texto: Opciones.bonito(a.florSecundaria), seleccionada: false),
            CajaOpcion(texto: '${a.numTallos} tallos', seleccionada: false),
          ],
        ),
        const SizedBox(height: 20),
        const EtiquetaCampo('Medidas'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            CajaOpcion(texto: '${a.alturaCm.toStringAsFixed(0)} cm de alto', seleccionada: false),
            CajaOpcion(texto: '≈ ${a.anchoCm.toStringAsFixed(0)} cm de ancho', seleccionada: false),
            CajaOpcion(texto: '${a.pesoKg.toStringAsFixed(1)} kg', seleccionada: false),
          ],
        ),
        const SizedBox(height: 26),
        if (a.descripcion.isNotEmpty)
          Text(
            a.descripcion,
            style: Tema.sans(const TextStyle(fontSize: 15, height: 1.75, color: Color(0xFF2E2E2E))),
          ),
        const SizedBox(height: 16),
        Text(
          'Cada arreglo se prepara el mismo día de la entrega. Al programar el '
          'envío calculamos la ruta, el clima y el nivel de cuidado que necesita.',
          style: Tema.sans(const TextStyle(fontSize: 15, height: 1.75, color: Color(0xFF2E2E2E))),
        ),
        if (a.floreroVidrio || a.incluyeAgua) ...[
          const SizedBox(height: 16),
          Text(
            'Ten en cuenta que este arreglo lleva ${[
              if (a.floreroVidrio) 'florero de vidrio',
              if (a.incluyeAgua) 'agua',
            ].join(' y ')}, por lo que requiere un traslado cuidadoso.',
            style: Tema.nota(const Color(0xFF2E2E2E)).copyWith(fontSize: 14.5),
          ),
        ],
      ],
    );
  }
}

/// Barra fija inferior: miniatura, nombre, precio y botón negro.
class _BarraCompra extends StatelessWidget {
  final Arreglo arreglo;
  final VoidCallback onTap;

  const _BarraCompra({required this.arreglo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: const BoxDecoration(
          color: Tema.blanco,
          border: Border(top: BorderSide(color: Tema.borde)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              height: 54,
              child: ImagenArreglo(url: arreglo.imagenUrl, florPrincipal: arreglo.florPrincipal, compacta: true),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    arreglo.nombre.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Tema.mayus(10.5),
                  ),
                  const SizedBox(height: 2),
                  Text(formatoPrecio(arreglo.precioMxn), style: Tema.mayus(10, Tema.grisSuave)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              height: 46,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                ),
                onPressed: onTap,
                child: const Text('PROGRAMAR ENVÍO'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "También te puede gustar": otros arreglos sobre fondo gris.
class _Relacionados extends StatefulWidget {
  final int actual;

  const _Relacionados({required this.actual});

  @override
  State<_Relacionados> createState() => _RelacionadosState();
}

class _RelacionadosState extends State<_Relacionados> {
  late final Future<List<Arreglo>> _otros;

  @override
  void initState() {
    super.initState();
    _otros = context.read<ApiService>().listarArreglos();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Arreglo>>(
      future: _otros,
      builder: (context, snapshot) {
        final otros = (snapshot.data ?? <Arreglo>[]).where((a) => a.id != widget.actual).take(6).toList();
        if (otros.isEmpty) return const SizedBox.shrink();
        return Container(
          color: Tema.niebla,
          padding: const EdgeInsets.fromLTRB(0, 40, 0, 40),
          child: Column(
            children: [
              const TituloSeccion('También te puede gustar'),
              const SizedBox(height: 28),
              SizedBox(
                height: 300,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: otros.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 16),
                  itemBuilder: (context, i) => SizedBox(
                    width: 170,
                    child: TarjetaArreglo(
                      arreglo: otros[i],
                      onTap: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (_) => DetalleScreen(arregloId: otros[i].id)),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
