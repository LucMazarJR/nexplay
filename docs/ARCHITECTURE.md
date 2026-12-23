# Resumo da Arquitetura
Este documento tem o objetivo de gerar uma visão geral da arquitetura, estrutura das pastas
e como foi pensado para funcionar o fluxo de desenvolvimento

## Estrutura do Projeto

O código fica em `lib/`, dividido em `core` (o que é usado pelo app inteiro) e `features`
(uma pasta por funcionalidade). Cada feature separa modelos, dados, estado, páginas e widgets.

```
lib/
├── main.dart                     # Abre o armazenamento, carrega a biblioteca e sobe o app
├── core/
│   ├── app_colors.dart           # Paleta de cores do design
│   ├── themes.dart               # ThemeData do app e estilos de texto (AppText)
│   ├── formatters.dart           # Datas em português ("12 set.", "há 3 semanas")
│   └── widgets/
│       ├── common.dart           # Peças pequenas: SectionLabel, TextTabs, RoundIconButton...
│       └── cover_art.dart        # Capa do jogo (imagem ou capa gerada com as iniciais)
└── features/
    ├── home/home_shell.dart      # Barra de navegação com as 3 abas
    ├── library/                  # Biblioteca: o centro do app
    │   ├── models/               # Game, GameStatus, SwipeSignal, LibraryFilter e opções dos formulários
    │   ├── data/                 # GameStore (jogos salvos), LibraryViewStore (filtros) e o seed
    │   ├── state/                # LibraryController + LibraryScope
    │   ├── pages/                # Grade da biblioteca e detalhe do jogo
    │   └── widgets/              # Card da grade, seletor de status e folha de filtros
    ├── catalog/                  # Integração com a API do RAWG
    │   ├── data/                 # RawgClient (HTTP) e traduções de gêneros/tags/plataformas
    │   ├── models/               # CatalogGame (jogo da busca online) e CatalogFilters
    │   ├── state/                # CatalogFeed: lista do RAWG carregada página por página
    │   ├── pages/                # "Ver tudo": grade com rolagem infinita
    │   └── widgets/              # Fileiras, cards, filtros e folha de detalhes
    ├── add_game/                 # Adicionar jogo (busca online e formulário manual)
    ├── discover/                 # Cards com swipe, filtros e recomendador (recommender.dart)
    └── search/                   # Busca em linguagem natural
```

## Como os dados fluem

1. `main.dart` cria um `LibraryController` com um `PrefsGameStore` e chama `load()`.
2. O controller é colocado na árvore com `LibraryScope` (um `InheritedNotifier`).
3. As telas leem com `LibraryScope.of(context)`. Isso inscreve a tela: quando o controller
   chama `notifyListeners()`, ela é redesenhada sozinha.
4. Dentro de callbacks (um botão, por exemplo) use `LibraryScope.read(context)`, que só lê
   sem inscrever.
5. Toda alteração (`add`, `update`, `setStatus`, `setRating`...) avisa as telas e salva no
   `GameStore`.

O `RawgClient` é entregue do mesmo jeito, pelo `CatalogScope`. Ele não muda durante o uso, então
é um `InheritedWidget` simples.

Não foi usado nenhum pacote de gerenciamento de estado (Provider, Riverpod, Bloc...): tudo é
feito com `ChangeNotifier` e `InheritedNotifier`, que já vêm no Flutter.

## Armazenamento

A biblioteca é guardada como JSON no `SharedPreferences` (`PrefsGameStore`). O `GameStore` é uma
interface, então dá para trocar por um banco (sqflite, drift, Isar...) sem mexer nas telas. Nos
testes é usado o `MemoryGameStore`, que guarda tudo em memória.

Capas escolhidas da galeria são copiadas para a pasta de documentos do app (`covers/`) e o
caminho fica salvo no jogo (`coverPath`). Capas do RAWG ficam como URL (`coverUrl`).

## Recomendação

`discover/recommender.dart` ordena os cards do Descobrir no próprio aparelho, sem servidor. Cada
jogo vira um vetor com gênero, tags, duração e plataforma, em que o que é raro pesa mais. O gosto da
pessoa é a média dos jogos finalizados (com a nota), dos que está jogando e dos que ela curtiu, menos
uma parte do que pulou. Curtidas e pulos (`SwipeSignal`) perdem força com o tempo.

Quem ainda não tem histórico vê a fila embaralhada, numa ordem fixa durante o dia. Os três cards da
tela não mudam sozinhos: só os de trás são reordenados depois de um gesto.

`Game.lastPlayedAt` guarda a última vez que a pessoa jogou. É marcado quando o jogo passa para
Jogando, em "Jogar agora" e em "Joguei hoje". Sem registro ele fica nulo, e o filtro por tempo só
mostra esse jogo em "Qualquer".

## Filtros da biblioteca

`LibraryFilter` guarda as plataformas, gêneros e tags escolhidos. No mesmo grupo as escolhas
somam (PC ou PlayStation); entre grupos, restringem (PC e RPG). Na plataforma vale a que a pessoa
escolheu para o jogo e, se não houver, a lista de plataformas em que ele existe.

A ordenação e os filtros são lembrados pelo `LibraryViewStore` (chave `library.view.v1`). Uma opção
que não existe mais na biblioteca é descartada ao abrir.

## Carga inicial (seed)

A lista de jogos que já existia numa planilha entra no app em dois passos:

1. `tool/build_seed.py` lê a planilha, limpa os nomes, junta os repetidos, procura cada jogo no
   RAWG (se houver chave) e gera `assets/seed/library.json`.
2. Com `--dart-define=SEED_LIBRARY=true`, `main.dart` chama `applySeed` antes de abrir o app.

Numa biblioteca vazia, o seed é importado inteiro. Se ela já tiver jogos, ele só completa os que
ainda não têm dados do RAWG e não desfaz nada que foi alterado no app. O `library.json` fica fora
do git, porque é a lista pessoal de quem usa.

## Visual

As cores e fontes vêm do design original (tema escuro, destaque roxo). Para uma tela nova combinar
com as outras, sem ficar carregada:

- Superfícies lisas, sem sombra ou gradiente, com cantos de 12 a 16. Borda só nos campos de texto.
- O roxo (`AppColors.accent`) fica para a ação principal e o item selecionado.
- Para alternar entre listas, use `TextTabs` em vez de uma fileira de botões.
- Cores e estilos de texto saem de `AppColors` e `AppText`, nunca escritos direto na tela.

## RAWG

- A chave vem de `--dart-define=RAWG_API_KEY=...` (veja o README). Sem ela,
  `RawgClient.isConfigured` é `false` e as telas mostram a alternativa manual.
- O RAWG devolve tudo em inglês. `RawgMappings` traduz gêneros, tags e plataformas para os
  nomes usados no app. Tags sem tradução são descartadas.
- "Em alta" e "Lançamentos" usam `RawgClient.popular()`, que ordena por quantas pessoas
  adicionaram o jogo. Só carregam quando a aba Buscar é aberta, para não gastar a cota da API.
- As capas são guardadas com a URL original. `CoverArt` pede ao RAWG o tamanho certo: pequeno na
  grade e nas listas, 1280 px nas capas grandes.
- Erros de rede viram `RawgException` com mensagem em português, pronta para mostrar na tela.

## Busca em linguagem natural

`search/query_parser.dart` lê a frase com regras simples (palavras-chave e expressões
regulares, sem acento e sem diferenciar maiúsculas) e devolve uma lista de `Criterion`
(plataforma, gênero, tag, duração, status). Esses filtros são usados para procurar na biblioteca
(`searchLibrary`) e convertidos em parâmetros da API do RAWG (`toRawgFilters`).

É uma primeira versão: para entender frases mais livres, dá para trocar o parser por um modelo
de linguagem mantendo o mesmo formato de saída (`List<Criterion>`).

## Testes

- `test/unit_test.dart`: modelo, iniciais da capa, datas, parser da busca e `RawgClient`
  (com `MockClient`, sem internet).
- `test/widget_test.dart`: fluxos das telas (adicionar, filtrar, finalizar e dar nota,
  remover, Descobrir, Buscar e adicionar pela busca online com o RAWG simulado).
- `test/library_seed_test.dart`: importação da carga inicial.
- `test/catalog_test.dart`: fileiras, "Ver tudo", filtros online e folha de detalhes.
- `test/library_filters_test.dart` e `test/cover_art_test.dart`: filtros salvos e tamanho das capas.
- `test/recommender_test.dart`, `test/discover_test.dart` e `test/last_played_test.dart`: ordem dos
  cards, filtros do Descobrir, sorteio e última vez que jogou.
- `test/regression_test.dart`: erros que já aconteceram e não podem voltar.
- `test/helpers.dart`: monta o app em tamanho de celular com uma biblioteca em memória.
