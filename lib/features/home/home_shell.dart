import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/features/pick/pages/pick_page.dart';
import 'package:nexplay/features/discover/pages/discover_page.dart';
import 'package:nexplay/features/home/app_menu.dart';
import 'package:nexplay/features/library/pages/game_library.dart';

/// Tela principal com a barra de navegação de baixo.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _scaffold = GlobalKey<ScaffoldState>();
  int _index = 0;
  bool _menuOpen = false;

  @override
  Widget build(BuildContext context) {
    final shell = Scaffold(
      key: _scaffold,
      onEndDrawerChanged: (open) => setState(() => _menuOpen = open),
      // Só pelo botão: arrastar da borda é o gesto de voltar do Android.
      endDrawer: const AppMenu(),
      endDrawerEnableOpenDragGesture: false,
      // IndexedStack mantém o estado de cada aba ao trocar.
      body: IndexedStack(
        index: _index,
        children: [
          const GameLibrary(),
          const PickPage(),
          DiscoverPage(visible: _index == 2),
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
              label: 'Escolher',
            ),
            NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore_rounded),
              label: 'Descobrir',
            ),
          ],
        ),
      ),
    );
    // O Flutter não avisa o Android de que o menu fecha com o voltar, e o
    // Android novo sairia do app. O PopScope avisa.
    return PopScope(
      canPop: !_menuOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _scaffold.currentState?.closeEndDrawer();
      },
      child: shell,
    );
  }
}
