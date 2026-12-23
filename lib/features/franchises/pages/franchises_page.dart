import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/franchises/franchise_flow.dart';
import 'package:nexplay/features/franchises/pages/franchise_page.dart';
import 'package:nexplay/features/library/models/franchises.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

/// Todas as franquias da biblioteca, aberta pelo menu lateral.
class FranchisesPage extends StatefulWidget {
  const FranchisesPage({super.key});

  @override
  State<FranchisesPage> createState() => _FranchisesPageState();
}

class _FranchisesPageState extends State<FranchisesPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final all = LibraryScope.of(context).franchises.all;
    final query = withoutAccents(_query.trim());
    final found = [
      for (final franchise in all)
        if (withoutAccents(franchise.name).contains(query)) franchise,
    ];

    return Scaffold(
      appBar: PageBar(
        title: 'Franquias',
        actions: [
          TextButton.icon(
            onPressed: () => createFranchise(context),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Nova'),
          ),
        ],
      ),
      body: all.isEmpty
          ? const Center(
              child: SingleChildScrollView(
                child: EmptyMessage(
                  icon: Icons.collections_bookmark_outlined,
                  title: 'Nenhuma franquia ainda',
                  message: 'Quando houver dois jogos da mesma série na biblioteca, eles se juntam aqui.',
                ),
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: found.isEmpty ? 2 : found.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) return _buildHeader();
                if (found.isEmpty) {
                  return const EmptyMessage(
                    icon: Icons.search_off_rounded,
                    title: 'Nada por aqui',
                    message: 'Nenhuma franquia com esse nome.',
                  );
                }
                return _FranchiseTile(franchise: found[index - 1]);
              },
            ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'No Escolher, cada franquia ocupa um card só, com o jogo da vez.',
            style: AppText.subtitle,
          ),
          const SizedBox(height: 16),
          SearchField(
            hint: 'Buscar franquia',
            onChanged: (value) => setState(() => _query = value),
          ),
        ],
      ),
    );
  }
}

class _FranchiseTile extends StatelessWidget {
  const _FranchiseTile({required this.franchise});

  final Franchise franchise;

  @override
  Widget build(BuildContext context) {
    final cover = franchise.next ?? franchise.games.first;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FranchisePage(name: franchise.name),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              height: 64,
              child: CoverArt(
                title: cover.name,
                imageUrl: cover.coverUrl,
                imagePath: cover.coverPath,
                radius: 8,
                monoSize: 20,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    franchise.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    franchiseSummary(franchise),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.subtitle,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: AppColors.textFaint,
            ),
          ],
        ),
      ),
    );
  }
}
