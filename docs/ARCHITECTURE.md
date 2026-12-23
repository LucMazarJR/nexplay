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
│   ├── stable_hash.dart          # Número fixo a partir de um texto, para sorteios que não mudam
│   └── widgets/
│       ├── common.dart           # Peças pequenas: PageBar, SearchField, TextTabs, RoundIconButton...
│       ├── filters.dart          # Peças das folhas de filtros
│       └── cover_art.dart        # Capa do jogo (imagem ou capa gerada com as iniciais)
└── features/
    ├── home/                     # Barra de navegação com as 3 abas e o menu lateral
    ├── library/                  # Biblioteca: o centro do app
    │   ├── models/               # Game, GameStatus, Franchises, LibraryFilter e opções dos formulários
    │   ├── data/                 # GameStore (jogos salvos), LibraryViewStore (filtros) e o seed
    │   ├── state/                # LibraryController + LibraryScope
    │   ├── pages/                # Biblioteca (em grade ou em lista) e detalhe do jogo
    │   ├── widgets/              # Card da grade, linha da lista, seletor de status e folha de filtros
    │   └── play_flow.dart        # "E Hades?": o que houve com o jogo anterior ao começar outro
    ├── catalog/                  # Integração com a API do RAWG
    │   ├── data/                 # RawgClient (HTTP), cache e traduções de gêneros/tags/plataformas
    │   ├── models/               # CatalogGame (jogo da busca online) e CatalogFilters
    │   ├── state/                # CatalogFeed: lista do RAWG carregada página por página
    │   ├── pages/                # "Ver tudo": grade com rolagem infinita
    │   └── widgets/              # Fileiras, cards, filtros e folha de detalhes
    ├── add_game/                 # Adicionar jogo (busca online e formulário manual)
    ├── pick/                     # Aba Escolher: cards com swipe, Próximos e recomendador
    ├── franchises/               # Lista de franquias e os jogos de cada uma
    ├── discover/                 # Aba Descobrir: jogos do RAWG que ainda não estão na biblioteca
    └── backup/                   # Salvar a biblioteca em um arquivo e restaurar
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

O backup (`features/backup`) é um JSON com jogos, gestos e as capas da galeria. O `file_picker` abre
a tela do Android para escolher onde salvar, então o arquivo pode ir direto para o Drive.

## Status

- **Novo**: ainda não jogou.
- **Jogando**: em geral um só. Ao começar outro, `settleCurrentGame` pergunta o que houve com ele.
- **Continuar**: jogou, parou e pretende voltar, nem que seja só por uma DLC ou um final. O que falta
  fica nas anotações e aparece no card.
- **Finalizado**: com nota. Se o jogo não tem final, `Game.endless` mostra "Sem fim" no lugar.
- **Larguei**: não aparece mais no Escolher e ensina o que não recomendar.

O que muda junto com o status (datas, sair de Próximos) está em um lugar só:
`LibraryController._afterStatusChange`.

`Game.stores` diz onde o jogo está. As lojas em `GameOptions.ownedStores` contam como "já tenho". Sem
nenhuma, o detalhe mostra "Ainda não tenho".

## Escolher

O baralho junta os grupos de `DeckGroup` (Novos, Continuar e Sem fim), cada um com a sua parte dos
cards. "Quero jogar" põe o jogo em Próximos (`Game.upNextAt`), e é de lá que ele vai para Jogando.

"Voltar" desfaz o último gesto da aba: tira o jogo de Próximos (ou da biblioteca, se era uma
sugestão) e apaga o `SwipeSignal`, para um toque errado não ensinar nada. O histórico só vale
enquanto o app está aberto.

## Franquias

`Franchises` agrupa os jogos de uma série pelo nome, e cada franquia entra no Escolher com um card
só: o mais antigo que a pessoa nunca jogou. Enquanto um jogo dela está em Jogando ou em Próximos, ela
não aparece.

Quando o nome engana, a pessoa arruma no menu Franquias, e isso fica em `Game.franchise`: nulo é
"descubra pelo nome", um texto é a franquia escolhida e vazio é "não é de nenhuma". O
`LibraryController.franchises` só refaz os grupos quando a biblioteca muda.

## Recomendação

`pick/recommender.dart` ordena os cards do Escolher no próprio aparelho, sem servidor. Cada
jogo vira um vetor com gênero, tags, duração e plataforma, em que o que é raro pesa mais. O gosto da
pessoa é a média dos jogos finalizados (com a nota), dos que está jogando e dos que ela curtiu, menos
uma parte do que pulou ou largou. O que foi jogado há pouco pesa mais, e curtidas e pulos
(`SwipeSignal`) perdem força com o tempo.

Duas coisas de curto prazo entram na conta: o que a pessoa acabou de curtir puxa os parecidos, e o
clima do último jogo (gênero, tags e duração) afasta os iguais, para variar. Dá para desligar essa
variação nos filtros.

Quem ainda não tem histórico vê a fila embaralhada, numa ordem fixa durante o dia. Os três cards da
tela não mudam sozinhos: só os de trás são reordenados depois de um gesto.

`Game.lastPlayedAt` guarda a última vez que a pessoa jogou. É marcado quando o jogo passa para
Jogando ou sai de lá, e em "Joguei hoje". Sem registro ele fica nulo, e o filtro por tempo só
mostra esse jogo em "Qualquer".

## Filtros da biblioteca

`LibraryFilter` guarda as lojas, plataformas, gêneros e tags escolhidos, se a pessoa já tem o jogo e
se os dados vieram do RAWG ou são só locais. No mesmo grupo as escolhas
somam (PC ou PlayStation); entre grupos, restringem (PC e RPG). Na plataforma vale a que a pessoa
escolheu para o jogo e, se não houver, a lista de plataformas em que ele existe.

A ordem padrão é "Mais recentes": o que entrou, mudou de status ou foi jogado por último
(`Game.latestAt`).

"Ver em lista", no menu lateral, é a mesma `GameLibrary` com `asList`: linhas no lugar da grade,
começando pelas maiores notas. Ela tem os seus próprios filtros, que não mexem na aba.

A ordenação e os filtros da aba são lembrados pelo `LibraryViewStore` (chave `library.view.v1`). Uma opção
que não existe mais na biblioteca é descartada ao abrir.

## Carga inicial (seed)

A lista de jogos que já existia numa planilha entra no app em dois passos:

1. `tool/build_seed.py` lê a planilha, limpa os nomes, junta os repetidos, procura cada jogo no
   RAWG (se houver chave) e gera `assets/seed/library.json`.
2. Com `--dart-define=SEED_LIBRARY=true`, `main.dart` chama `applySeed` antes de abrir o app.

Numa biblioteca vazia, o seed é importado inteiro. Se ela já tiver jogos, ele só completa os que
ainda não têm dados do RAWG e não desfaz nada que foi alterado no app. O `library.json` fica fora
do git, porque é a lista pessoal de quem usa.

Todos os jogos entram no mesmo instante, então cada um recebe uma diferença de segundos
(`_shuffledMoment`) para a lista não abrir na ordem da planilha.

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
  adicionaram o jogo. "Recomendados pra você" usa os gêneros preferidos do `Recommender`. Cada
  fileira é um `CatalogFeed`, que esconde o que já está na biblioteca e só carrega quando a aba
  Descobrir é aberta.
- O plano grátis tem um limite de pedidos por mês. `ResponseCache` guarda as respostas na pasta de
  cache do app: listas por 3 dias, buscas por 7 e detalhes por 30. Sem internet ou sem cota, vale a
  resposta vencida.
- As capas são guardadas com a URL original. `CoverArt` pede ao RAWG o tamanho certo: pequeno na
  grade e nas listas, 1280 px nas capas grandes.
- Erros de rede viram `RawgException` com mensagem em português, pronta para mostrar na tela.

## Testes

- `test/unit_test.dart`: modelo, iniciais da capa, datas e `RawgClient`
  (com `MockClient`, sem internet).
- `test/widget_test.dart`: fluxos das telas (adicionar, filtrar, finalizar e dar nota,
  remover, Escolher e adicionar pela busca online com o RAWG simulado).
- `test/library_rules_test.dart`: o que muda junto com o status.
- `test/library_seed_test.dart`: importação da carga inicial.
- `test/backup_test.dart` e `test/response_cache_test.dart`: arquivo de backup e cache do RAWG.
- `test/catalog_test.dart`: aba Descobrir, "Ver tudo", filtros online e folha de detalhes.
- `test/library_filters_test.dart` e `test/cover_art_test.dart`: filtros salvos e tamanho das capas.
- `test/recommender_test.dart`, `test/pick_test.dart`, `test/franchises_test.dart` e
  `test/last_played_test.dart`: ordem dos cards, filtros do Escolher, Próximos, franquias e última
  vez que jogou.
- `test/franchise_pages_test.dart` e `test/library_list_test.dart`: telas abertas pelo menu lateral.
- `test/regression_test.dart`: erros que já aconteceram e não podem voltar.
- `test/helpers.dart`: monta o app em tamanho de celular com uma biblioteca em memória.
