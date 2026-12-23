import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/features/discover/pages/discover_page.dart';
import 'package:nexplay/features/library/pages/game_library.dart';
import 'package:nexplay/features/search/pages/smart_search_page.dart';

/// Tela principal com a barra de navegação de baixo.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack mantém o estado de cada aba ao trocar.
      body: IndexedStack(
        index: _index,
        children: [
          const GameLibrary(),
          const DiscoverPage(),
          SmartSearchPage(visible: _index == 2),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (index) => setState(() => _index = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: 'Biblioteca',
            ),
            NavigationDestination(
              icon: Icon(Icons.style_outlined),
              selectedIcon: Icon(Icons.style_rounded),
              label: 'Descobrir',
            ),
            NavigationDestination(
              icon: Icon(Icons.search_rounded),
              label: 'Buscar',
            ),
          ],
        ),
      ),
    );
  }
}
