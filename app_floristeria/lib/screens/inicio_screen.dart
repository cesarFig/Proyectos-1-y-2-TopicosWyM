import 'package:flutter/material.dart';

import 'ajustes_screen.dart';
import 'asistente_screen.dart';
import 'catalogo_screen.dart';
import 'consulta_folio_screen.dart';

/// Contenedor principal con barra de navegación inferior:
/// Catálogo · Rastrear (consulta por folio) · Asistente (chat) · Ajustes.
///
/// IndexedStack conserva el estado de cada pestaña (búsqueda, folio escrito).
class InicioScreen extends StatefulWidget {
  const InicioScreen({super.key});

  @override
  State<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends State<InicioScreen> {
  int _indice = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _indice,
        children: const [
          CatalogoScreen(),
          ConsultaFolioScreen(),
          AsistenteScreen(),
          AjustesScreen(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFDCDCDC))),
        ),
        child: NavigationBar(
          selectedIndex: _indice,
          onDestinationSelected: (i) {
            FocusManager.instance.primaryFocus?.unfocus();
            setState(() => _indice = i);
          },
          // Sin tooltips: evitan avisos del rastreador del mouse en web/escritorio.
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.local_florist_outlined),
              selectedIcon: Icon(Icons.local_florist),
              label: 'CATÁLOGO',
              tooltip: '',
            ),
            NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2),
              label: 'RASTREAR',
              tooltip: '',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat_bubble),
              label: 'ASISTENTE',
              tooltip: '',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_outlined),
              selectedIcon: Icon(Icons.tune),
              label: 'AJUSTES',
              tooltip: '',
            ),
          ],
        ),
      ),
    );
  }
}
