import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/add_game/add_game_flow.dart';
import 'package:nexplay/features/add_game/pages/add_game_manual_page.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/data/rawg_mappings.dart';
import 'package:nexplay/features/catalog/models/catalog_filters.dart';
import 'package:nexplay/features/catalog/state/catalog_feed.dart';
import 'package:nexplay/features/catalog/widgets/catalog_shelf.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/pick/recommender.dart';

/// Jogos do RAWG que ainda não estão na biblioteca.
class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key, this.visible = true});

  /// A aba está aberta? O HomeShell constrói todas as abas de uma vez, e as
  /// fileiras só devem carregar quando esta aparecer.
  final bool visible;

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  /// Vira true quando a aba é aberta pela primeira vez e não volta atrás.
  late bool _opened = widget.visible;

  // Tudo abaixo é criado quando a aba abre e dura a sessão inteira.

  /// Aqui a ideia é achar jogos do gosto da pessoa, não o próximo a jogar.
  /// Por isso não varia do último, como o Escolher faz.
  late final _taste = Recommender(
    library: LibraryScope.read(context).games,
    signals: LibraryScope.read(context).signals,
    vary: false,
  );
  late final _favorites = _taste.topGenres(3);
  late final _forYou = _feed(const CatalogFilters(), taste: _taste);
  late final _trending = _feed(
    const CatalogFilters(period: ReleasePeriod.ultimos12Meses),
  );
  late final _releases = _feed(
    const CatalogFilters(period: ReleasePeriod.ultimos60Dias),
  );

  /// Os preferidos primeiro.
  late final List<String> _genres = {
    ..._favorites,
    ...RawgMappings.genres.values,
  }.toList();
  late String _genre = _genres.first;

  /// Um feed por gênero, criado quando ele é escolhido.
  final Map<String, CatalogFeed> _byGenre = {};

  CatalogFeed _feed(CatalogFilters filters, {Recommender? taste}) =>
      CatalogFeed(
        CatalogScope.of(context),
        LibraryScope.read(context),
        filters,
        taste: taste,
      );

  @override
  void didUpdateWidget(DiscoverPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.visible || oldWidget.visible) return;
    if (!_opened) {
      _opened = true;
    } else if (CatalogScope.of(context).isConfigured) {
      // Enquanto a aba está aberta, o que foi adicionado fica no lugar, com um
      // sinal de visto. Ao voltar, já não é novidade.
      for (final feed in [_forYou, _trending, _releases, ..._byGenre.values]) {
        feed.hideOwned();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final configured = CatalogScope.of(context).isConfigured;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(top: 24, bottom: 32),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: const Text('Descobrir', style: AppText.pageTitle),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'O que ainda não está na sua biblioteca',
                    style: AppText.subtitle,
                  ),
                  if (configured) ...[
                    const SizedBox(height: 16),
                    _buildSearchField(),
                  ],
                ],
              ),
            ),
            if (!configured)
              _buildOffline()
            else if (_opened)
              ..._buildShelves(),
          ],
        ),
      ),
    );
  }

  /// Parece um campo, mas só abre a tela que busca pelo nome.
  Widget _buildSearchField() {
    return TextField(
      readOnly: true,
      canRequestFocus: false,
      onTap: () => openAddGame(context),
      style: const TextStyle(fontSize: 15),
      decoration: const InputDecoration(
        hintText: 'Buscar um jogo pelo nome',
        prefixIcon: Icon(
          Icons.search_rounded,
          color: AppColors.textFaint,
          size: 20,
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 14),
      ),
    );
  }

  List<Widget> _buildShelves() {
    return [
      if (_favorites.isNotEmpty)
        CatalogShelf(
          title: 'Recomendados pra você',
          feed: _forYou,
          header: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              'Pelo que você jogou e curtiu de ${joinNames(_favorites)}',
              style: AppText.subtitle,
            ),
          ),
        ),
      CatalogShelf(title: 'Em alta', feed: _trending),
      CatalogShelf(title: 'Lançamentos', feed: _releases),
      CatalogShelf(
        title: 'Por gênero',
        allTitle: _genre,
        feed: _byGenre[_genre] ??= _feed(
          CatalogFilters(genre: _genre),
          taste: _taste,
        ),
        header: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextTabs<String>(
            value: _genre,
            onChanged: (genre) => setState(() => _genre = genre),
            options: [for (final genre in _genres) (genre, genre, null)],
          ),
        ),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: RawgCredit(),
      ),
    ];
  }

  Widget _buildOffline() {
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: EmptyMessage(
        icon: Icons.explore_off_outlined,
        title: 'Sem novidades por aqui',
        message: 'Esta aba usa os dados do RAWG, e falta a chave dele. Você ainda pode adicionar jogos à mão.',
        action: OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const AddGameManualPage()),
          ),
          child: const Text('Adicionar à mão'),
        ),
      ),
    );
  }
}
