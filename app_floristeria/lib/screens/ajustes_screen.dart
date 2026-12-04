import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../widgets/estados.dart';

/// Permite cambiar la URL del backend sin recompilar (se guarda con
/// shared_preferences).
class AjustesScreen extends StatefulWidget {
  const AjustesScreen({super.key});

  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _url;
  bool _probando = false;
  String? _resultado;
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    _url = TextEditingController(text: context.read<Config>().baseUrl);
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    await context.read<Config>().guardar(_url.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('URL guardada: ${context.read<Config>().baseUrl}')),
    );
  }

  /// Guarda y llama al catálogo para confirmar que el servidor responde.
  Future<void> _probar() async {
    if (!_form.currentState!.validate()) return;
    await context.read<Config>().guardar(_url.text);
    if (!mounted) return;
    setState(() {
      _probando = true;
      _resultado = null;
    });
    try {
      final arreglos = await context.read<ApiService>().listarArreglos();
      _ok = true;
      _resultado = 'Conexión correcta: ${arreglos.length} arreglos en el catálogo.';
    } on ApiException catch (e) {
      _ok = false;
      _resultado = e.mensaje;
    } finally {
      if (mounted) setState(() => _probando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AJUSTES')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text('CONEXIÓN', style: Tema.etiqueta(Tema.oro)),
            const SizedBox(height: 6),
            Text('SERVIDOR DE LA FLORERÍA', style: Tema.mayus(19)),
            const SizedBox(height: 6),
            Text(
              'Dirección del backend Django al que se conecta la app.',
              style: Tema.nota(),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _url,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'URL del servidor Django',
                helperText: 'Sin /traslados al final. Ej. http://192.168.1.70:8000',
                prefixIcon: Icon(Icons.dns_outlined),
              ),
              validator: Config.validar,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in Config.sugerencias.entries)
                  ActionChip(
                    label: Text(s.key),
                    onPressed: () => setState(() => _url.text = s.value),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _probando ? null : _guardar,
              icon: const Icon(Icons.save_outlined),
              label: const Text('GUARDAR'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _probando ? null : _probar,
              icon: _probando
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.wifi_tethering),
              label: const Text('GUARDAR Y PROBAR CONEXIÓN'),
            ),
            TextButton(
              onPressed: _probando
                  ? null
                  : () async {
                      await context.read<Config>().restablecer();
                      setState(() => _url.text = Config.baseUrlPorDefecto);
                    },
              child: const Text('RESTABLECER (EMULADOR 10.0.2.2)'),
            ),
            const SizedBox(height: 12),
            if (_resultado != null)
              _ok
                  ? Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Tema.humo,
                        border: Border(left: BorderSide(color: Tema.tinta, width: 2)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check, color: Tema.tinta),
                          const SizedBox(width: 10),
                          Expanded(child: Text(_resultado!, style: Tema.sans())),
                        ],
                      ),
                    )
                  : AvisoError(mensaje: _resultado!),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('AYUDA', style: Tema.etiqueta(Tema.oro, 10)),
                    const SizedBox(height: 8),
                    Text(
                      'Emulador Android: http://10.0.2.2:8000\n'
                      'Celular físico: la IP de la PC en la misma red Wi-Fi '
                      '(ipconfig, dirección IPv4) y Django con runserver 0.0.0.0:8000.',
                      style: Tema.sans(const TextStyle(color: Tema.gris, height: 1.55, fontSize: 13.5)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
