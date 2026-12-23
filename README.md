# nexplay

App Flutter para organizar a sua biblioteca de jogos: o que você tem, o que está jogando e o que já zerou.

## O que dá para fazer

- **Biblioteca**: grade com todos os jogos, filtro por status (Novo, Jogando, Finalizado), busca pelo nome e ordenação.
- **Detalhe do jogo**: trocar o status, dar nota de 1 a 5 quando finalizar, ver tags e descrição e escrever anotações.
- **Adicionar jogo**: buscando online (capa, gênero, plataformas e descrição vêm do RAWG) ou preenchendo à mão, com capa da galeria.
- **Descobrir**: cards para arrastar. Na "fila", arrastar para a direita move o jogo para Jogando. Em "Jogos novos", adiciona a sugestão na biblioteca. Cada gesto fica salvo para melhorar recomendações no futuro.
- **Buscar**: escreva o que está a fim de jogar ("algo curto e tranquilo no Switch") e o app transforma a frase em filtros, procurando na biblioteca e no RAWG.

Tudo fica salvo no próprio aparelho.

## Como rodar

```bash
flutter pub get
flutter run
```

### Busca online (RAWG)

A busca online, as sugestões do Descobrir e a seção "Para descobrir" usam a API gratuita do [RAWG](https://rawg.io/apidocs). Sem chave, o app funciona normalmente, só que sem essas partes.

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
