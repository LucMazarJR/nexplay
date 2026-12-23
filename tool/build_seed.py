"""Gera assets/seed/library.json a partir da planilha de jogos.

    py tool/build_seed.py planilha.xlsx

Com uma chave do RAWG (config.json ou variável RAWG_API_KEY), cada jogo é
associado ao RAWG: capa, gênero, tags, plataformas, descrição... Sem chave, o
seed sai só com os dados da planilha. As respostas ficam em build/seed/, então
rodar de novo continua de onde parou.
"""

import concurrent.futures as futures
import difflib
import json
import os
import re
import sys
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / "assets/seed/library.json"
CACHE = ROOT / "build/seed/rawg_cache.json"
REPORT = ROOT / "build/seed/sem_rawg.txt"
NS = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"

STATUS = {"Sim": "finalizado", "Quase": "continuar", "SF": "finalizado", "Não": "novo"}
PROGRESS = ["novo", "continuar", "finalizado"]
STORES = {"Steam": "Steam", "GOG": "GOG", "Prime": "Prime", "Epic": "Epic",
          "Epic Games": "Epic", "PS": "PlayStation", "PS4": "PlayStation"}
MIN_SCORE = 0.86

# Opcional e fora do git, para o que o RAWG não acha do jeito que foi escrito:
#   "nomes": {"nome na planilha": "nome certo"}
#   "rawg": {"nome certo": "nome no RAWG"}  (null = não está lá)
#   "jogando": {"nome certo": "anotação"}
FIXES_FILE = ROOT / "tool/seed_fixes.json"
FIXES = json.loads(FIXES_FILE.read_text("utf-8")) if FIXES_FILE.exists() else {}
NAMES = FIXES.get("nomes", {})
RAWG_NAMES = FIXES.get("rawg", {})
PLAYING = FIXES.get("jogando", {})


def read_rows(path):
    """Lê a primeira aba do .xlsx só com a biblioteca padrão."""
    with zipfile.ZipFile(path) as z:
        shared = [
            "".join(t.text or "" for t in si.iter(NS + "t"))
            for si in ET.fromstring(z.read("xl/sharedStrings.xml"))
        ]
        sheet = ET.fromstring(z.read("xl/worksheets/sheet1.xml"))
    for row in sheet.iter(NS + "row"):
        cells = {}
        for c in row.findall(NS + "c"):
            v = c.find(NS + "v")
            if v is not None:
                text = shared[int(v.text)] if c.get("t") == "s" else v.text
                cells[re.sub(r"\d", "", c.get("r"))] = text.strip()
        yield cells


def clean_name(raw):
    name = raw.replace("™", "").replace("*", "")
    name = re.sub(r"\s*\(\d+\)\s*$", "", name.strip())  # "(3)" = ordem da série
    name = re.sub(r"\s+", " ", name).strip()
    name = re.sub(r"\s1$", "", name)
    return NAMES.get(name, name)


def platforms_for(where):
    parts = {p.strip() for p in where.split("/") if p.strip()}
    playstation = {p for p in parts if p.startswith("PS")}
    found = ["PC"] if parts - playstation or not parts else []
    return found + (["PlayStation"] if playstation else [])


def stores_for(where):
    """Só as lojas. Qualquer outra coisa quer dizer que ainda não tem o jogo."""
    parts = [p.strip() for p in where.split("/")]
    return list(dict.fromkeys(STORES[p] for p in parts if p in STORES))


def read_games(path):
    games = {}
    for row in list(read_rows(path))[1:]:
        if not row.get("A"):
            continue
        name = clean_name(row["A"])
        where, todo = row.get("C", ""), row.get("D", "")
        game = {
            "name": name,
            "status": STATUS.get(row.get("B"), "novo"),
            "where": where,
            "todo": "" if todo in ("", "Jogar", "Finalizado", "SF") else todo,
            "endless": row.get("B") == "SF",
        }
        old = games.get(key(name))
        if old:  # repetido na planilha: junta os dois
            game["status"] = max(old["status"], game["status"], key=PROGRESS.index)
            game["where"] = "/".join(
                dict.fromkeys(p for p in (old["where"] + "/" + where).split("/") if p)
            )
            game["todo"] = old["todo"] or game["todo"]
            game["endless"] = old["endless"] or game["endless"]
        games[key(name)] = game
    return list(games.values())


ROMAN = {"ii": "2", "iii": "3", "iv": "4", "v": "5", "vi": "6", "vii": "7",
         "viii": "8", "ix": "9", "x": "10", "xi": "11", "xii": "12",
         "xiii": "13", "xiv": "14", "xv": "15"}


def key(name):
    text = unicodedata.normalize("NFKD", name.lower())
    text = "".join(c for c in text if not unicodedata.combining(c))
    text = re.sub(r"['’]", "", text)
    return " ".join(ROMAN.get(w, w) for w in re.findall(r"[a-z0-9]+", text))


def score(wanted, found):
    a, b = key(wanted), key(found)
    if a == b:
        return 1.0
    # Número diferente é outro jogo da série ("Portal" x "Portal 2").
    if re.findall(r"\d+", a) != re.findall(r"\d+", b):
        return 0.0
    return difflib.SequenceMatcher(None, a, b).ratio()


def choose(name, results):
    """Melhor resultado; no empate, o mais popular."""
    ranked = sorted(
        results,
        key=lambda r: (score(name, r["name"]), r.get("added") or 0),
        reverse=True,
    )
    if ranked and score(name, ranked[0]["name"]) >= MIN_SCORE:
        return ranked[0]
    return None


def fetch(path, params, api_key):
    query = urllib.parse.urlencode({**params, "key": api_key})
    request = urllib.request.Request(
        f"https://api.rawg.io/api/{path}?{query}",
        headers={"User-Agent": "seed-builder"},
    )
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return json.load(response)
        except urllib.error.HTTPError as e:
            if e.code in (401, 403):
                sys.exit("O RAWG recusou a chave. Confira o config.json.")
            if e.code == 404 or attempt == 2:
                raise
        except (urllib.error.URLError, TimeoutError):
            if attempt == 2:
                raise


def slim(game, details):
    """Só os campos que o app usa, no mesmo formato da API."""
    slugs = lambda items: [{"slug": i["slug"]} for i in items or []]
    nested = lambda items: [
        {"platform": {"slug": i["platform"]["slug"]}} for i in items or []
    ]
    developers = details.get("developers") or []
    return {
        "id": game["id"],
        "name": game["name"],
        "released": game.get("released"),
        "background_image": game.get("background_image"),
        "playtime": game.get("playtime"),
        "rating": game.get("rating"),
        "genres": slugs(game.get("genres")),
        "tags": slugs(game.get("tags")),
        "parent_platforms": nested(game.get("parent_platforms")),
        "platforms": nested(game.get("platforms")),
        "description": (details.get("description_raw") or "").strip()[:900],
        "developer": developers[0]["name"] if developers else None,
    }


def lookup(name, api_key):
    name = RAWG_NAMES.get(name, name)
    if name is None:
        return None
    query = re.sub(r"\s*\((\d{4})\)$", "", name)
    results = fetch("games", {"search": query, "page_size": 10}, api_key)["results"]
    match = choose(name, results)
    if match is None and query != name:
        year = name[-5:-1]
        same_year = [r for r in results if (r.get("released") or "")[:4] == year]
        match = choose(query, same_year)
    if match is None:
        return None
    return slim(match, fetch(f"games/{match['id']}", {}, api_key))


def api_key():
    config = ROOT / "config.json"
    if config.exists():
        value = json.loads(config.read_text("utf-8")).get("RAWG_API_KEY")
        if value:
            return value
    return os.environ.get("RAWG_API_KEY")


def associate(games, token):
    cache = json.loads(CACHE.read_text("utf-8")) if CACHE.exists() else {}
    pending = [g["name"] for g in games if g["name"] not in cache]
    CACHE.parent.mkdir(parents=True, exist_ok=True)
    failed = 0
    with futures.ThreadPoolExecutor(4) as pool:
        jobs = {pool.submit(lookup, name, token): name for name in pending}
        for done, job in enumerate(futures.as_completed(jobs), 1):
            try:
                cache[jobs[job]] = job.result()
            except SystemExit:
                pool.shutdown(cancel_futures=True)
                raise
            except Exception as e:  # rede instável: tenta na próxima rodada
                failed += 1
                print(f"  falhou: {jobs[job]} ({type(e).__name__})")
            if done % 50 == 0 or done == len(jobs):
                CACHE.write_text(json.dumps(cache, ensure_ascii=False), "utf-8")
                print(f"  {done}/{len(jobs)}")
    missing = [g["name"] for g in games if not cache.get(g["name"])]
    REPORT.write_text("\n".join(missing), "utf-8")
    print(f"RAWG: {len(games) - len(missing)} associados, {len(missing)} sem par "
          f"({failed} por erro). Lista em {REPORT.relative_to(ROOT)}")
    return cache


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    games = read_games(sys.argv[1])
    token = api_key()
    rawg = associate(games, token) if token else {}
    if not token:
        print("Sem chave do RAWG: seed só com os dados da planilha.")

    used, output = set(), []
    for game in games:
        data = rawg.get(game["name"])
        if data and data["id"] in used:  # dois nomes caíram no mesmo jogo
            data = None
        if data:
            used.add(data["id"])
            # Nome corrigido à mão fica; os outros usam a grafia do RAWG.
            if game["name"] in NAMES.values():
                data = {**data, "name": game["name"]}
        playing = PLAYING.get(game["name"])
        output.append({
            "id": "seed-" + key(game["name"]).replace(" ", "-"),
            "name": game["name"],
            "status": "jogando" if playing else game["status"],
            "recent": bool(playing),
            "endless": game["endless"],
            "platforms": platforms_for(game["where"]),
            "stores": stores_for(game["where"]),
            "notes": playing or game["todo"],
            "rawg": data,
        })
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    lines = ",\n".join(json.dumps(g, ensure_ascii=False) for g in output)
    OUTPUT.write_text(f"[\n{lines}\n]\n", "utf-8")
    print(f"{len(output)} jogos em {OUTPUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
