# nexplay

App Flutter para organizar a sua biblioteca de jogos: o que você tem, o que está jogando e o que já zerou.

## O que dá para fazer

- **Biblioteca**: grade com todos os jogos, abas por status (Novo, Jogando, Continuar, Finalizado, Larguei), busca pelo nome, filtros (se já tem, onde, plataforma, gênero, tags) e ordenação.
- **Detalhe do jogo**: trocar o status, dar nota de 1 a 5 quando finalizar (arrastando nas estrelas, dá para pôr 3,2), ver tags e descrição e escrever anotações. Aberto pela biblioteca, arrastar para o lado passa para o jogo vizinho, e ao voltar a biblioteca está no último visto.
- **Adicionar jogo**: buscando online (capa, gênero, plataformas e descrição vêm do RAWG) ou preenchendo à mão, com capa da galeria.
- **Escolher**: cards para arrastar e decidir o que jogar. Arrastar para a direita põe o jogo em Próximos. A ordem aprende com as notas e com cada gesto, e evita repetir o clima do último jogo. Dá para voltar o último card.
- **Descobrir**: jogos que ainda não estão na biblioteca: recomendados, em alta, lançamentos e por gênero. DLCs e expansões não aparecem, nem na busca pelo nome.
- **Lista** (menu lateral): a biblioteca em linhas, das maiores notas para as menores, com os mesmos filtros.
- **Franquias** (menu lateral): os jogos de cada série juntos. Dá para pôr, tirar, trocar o nome e criar outras.
- **Ainda não lançaram** (menu lateral): os jogos que ainda vão sair, por data. Eles só entram no Escolher no dia do lançamento.
- **Backup** (menu lateral): salva tudo em um arquivo (no Drive, por exemplo) e restaura depois.

Tudo fica salvo no próprio aparelho.

## Como rodar

```bash
flutter pub get
flutter run
```

### Busca online (RAWG)

A busca online, a aba Descobrir e os "Jogos novos" do Escolher usam a API gratuita do [RAWG](https://rawg.io/apidocs). Sem chave, o app funciona normalmente, só que sem essas partes.

1. Crie uma conta e pegue sua chave em https://rawg.io/apidocs.
2. Rode passando a chave:

```bash
flutter run --dart-define=RAWG_API_KEY=sua_chave
```

Se preferir não digitar toda vez, crie um arquivo `config.json` (ele já está no `.gitignore`):

```json
{ "RAWG_API_KEY": "sua_chave" }
```

e rode com:

```bash
flutter run --dart-define-from-file=config.json
```

### Biblioteca inicial (seed)

Dá para começar com os jogos de uma planilha (colunas: nome, finalizado, onde, o que falta). Primeiro gere o arquivo `assets/seed/library.json`, que não vai para o git por ter dados pessoais:

```bash
py tool/build_seed.py planilha.xlsx
```

Com a chave do RAWG no `config.json`, os jogos ganham capa, gênero, tags e descrição. Depois rode o app com:

```bash
flutter run --dart-define=SEED_LIBRARY=true
```

Com a biblioteca vazia, importa tudo; se já houver jogos, só completa os dados do RAWG que faltam. Também dá para pôr `"SEED_LIBRARY": "true"` no `config.json`.

## Testes

```bash
flutter test
```

## Estrutura

Veja [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Créditos

- Dados de jogos: [RAWG](https://rawg.io).
- Fontes: DM Sans e Bricolage Grotesque (SIL Open Font License, licenças em `assets/fonts`).
