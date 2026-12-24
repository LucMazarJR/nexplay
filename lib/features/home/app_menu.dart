import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/backup/backup_flow.dart';
import 'package:nexplay/features/franchises/pages/franchises_page.dart';
import 'package:nexplay/features/library/pages/game_library.dart';
import 'package:nexplay/features/library/pages/upcoming_page.dart';

/// Menu lateral, aberto pelo botão no alto da Biblioteca.
class AppMenu extends StatelessWidget {
  const AppMenu({super.key});

  @override
  Widget build(BuildContext context) {
    // O menu sai da tela ao fechar; quem abre as páginas é a tela de baixo.
    final shell = Scaffold.of(context);
    void close(void Function(BuildContext context) open) {
      shell.closeEndDrawer();
      open(shell.context);
    }

    void goTo(Widget page) => close(
      (context) =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => page)),
    );

    return Drawer(
      width: 304,
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(28)),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            const _MenuTitle('Biblioteca'),
            _MenuItem(
              icon: Icons.format_list_numbered_rounded,
              title: 'Ver em lista',
              subtitle: 'Pelas suas notas, com filtros',
              onTap: () => goTo(const GameLibrary(asList: true)),
            ),
            _MenuItem(
              icon: Icons.collections_bookmark_outlined,
              title: 'Franquias',
              subtitle: 'Os jogos de cada série',
              onTap: () => goTo(const FranchisesPage()),
            ),
            _MenuItem(
              icon: Icons.event_outlined,
              title: 'Ainda não lançaram',
              subtitle: 'Por data, fora do Escolher',
              onTap: () => goTo(const UpcomingPage()),
            ),
            const SizedBox(height: 20),
            const _MenuTitle('Backup'),
            _MenuItem(
              icon: Icons.save_alt_rounded,
              title: 'Salvar backup',
              subtitle: 'Um arquivo para guardar no Drive ou onde preferir',
              onTap: () => close(saveBackup),
            ),
            _MenuItem(
              icon: Icons.restore_rounded,
              title: 'Restaurar backup',
              subtitle: 'Troca a biblioteca atual pela do arquivo',
              onTap: () => close(restoreBackup),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 28, 24, 0),
              child: RawgCredit(),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTitle extends StatelessWidget {
  const _MenuTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
    child: SectionLabel(text),
  );
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
    leading: Icon(icon, color: AppColors.textMuted),
    title: Text(title, style: const TextStyle(fontSize: 15.5)),
    subtitle: Text(subtitle, style: AppText.subtitle.copyWith(fontSize: 13)),
    onTap: onTap,
  );
}
