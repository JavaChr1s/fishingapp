#!/usr/bin/env python3
"""Sucht und lädt frei nutzbare Fischtafeln von Wikimedia Commons.

Läuft in GitHub Actions (siehe .github/workflows/species-images.yml), weil
die Entwicklungsumgebung keinen Zugriff auf Wikimedia hat. Lokal genauso
nutzbar:

    python3 tool/species_images/fetch.py candidates   # Vorschläge + Vorschaubilder
    python3 tool/species_images/fetch.py fetch        # Auswahl in hoher Auflösung laden

Es werden nur Dateien mit gemeinfreiem Status oder CC0/CC BY/CC BY-SA
übernommen. Lizenz, Urheber und Quelle landen in JSON-Dateien, aus denen die
App die Bildnachweise erzeugt.
"""
from __future__ import annotations

import json
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
API = "https://commons.wikimedia.org/w/api.php"
UA = "KescherBuildBot/1.0 (species illustration fetcher; python-urllib)"

# Ältere wissenschaftliche Namen, unter denen Bloch (1782–1795) und andere
# historische Werke die Arten führen.
SYNONYMS: dict[str, list[str]] = {
    "zander": ["Perca lucioperca", "Lucioperca sandra", "Stizostedion lucioperca"],
    "rapfen": ["Cyprinus aspius", "Aspius aspius", "Aspius rapax"],
    "quappe": ["Gadus lota"],
    "aal": ["Muraena anguilla", "Anguilla vulgaris"],
    "kaulbarsch": ["Perca cernua", "Acerina cernua"],
    "bachforelle": ["Salmo fario", "Trutta fario", "Salmo trutta"],
    "seeforelle": ["Salmo lacustris", "Trutta lacustris", "Salmo trutta"],
    "meerforelle": ["Salmo trutta", "Trutta trutta"],
    "regenbogenforelle": ["Salmo gairdneri", "Salmo irideus", "Salmo gairdnerii"],
    "bachsaibling": ["Salmo fontinalis", "Salvelinus fontinalis"],
    "seesaibling": ["Salmo salvelinus", "Salvelinus alpinus", "Salmo alpinus"],
    "aesche": ["Salmo thymallus", "Thymallus vulgaris"],
    "huchen": ["Salmo hucho"],
    "grosse_maraene": ["Salmo lavaretus", "Coregonus lavaretus", "Salmo wartmanni"],
    "kleine_maraene": ["Salmo albula"],
    "ostseeschnaepel": ["Salmo maraena", "Coregonus maraena"],
    "nordseeschnaepel": ["Salmo oxyrinchus", "Coregonus oxyrhynchus"],
    "schleie": ["Cyprinus tinca", "Tinca vulgaris"],
    "blei": ["Cyprinus brama", "Abramis brama"],
    "guester": ["Cyprinus blicca", "Cyprinus bjoerkna", "Blicca bjoerkna"],
    "rotauge": ["Cyprinus rutilus", "Leuciscus rutilus"],
    "rotfeder": ["Cyprinus erythrophthalmus", "Leuciscus erythrophthalmus"],
    "aland": ["Cyprinus idus", "Cyprinus jeses", "Leuciscus idus", "Idus melanotus"],
    "doebel": ["Cyprinus cephalus", "Cyprinus dobula", "Leuciscus cephalus", "Squalius cephalus"],
    "hasel": ["Cyprinus leuciscus", "Leuciscus vulgaris"],
    "nase": ["Cyprinus nasus", "Chondrostoma nasus"],
    "barbe": ["Cyprinus barbus", "Barbus fluviatilis"],
    "karausche": ["Cyprinus carassius", "Carassius vulgaris"],
    "giebel": ["Cyprinus gibelio", "Carassius auratus gibelio"],
    "graskarpfen": ["Ctenopharyngodon idellus", "Leuciscus idella"],
    "mairenke": ["Cyprinus chalcoides", "Alburnus chalcoides", "Alburnus mento"],
    "ukelei": ["Cyprinus alburnus", "Alburnus lucidus"],
    "gruendling": ["Cyprinus gobio", "Gobio fluviatilis"],
    "zope": ["Cyprinus ballerus", "Abramis ballerus"],
    "zaehrte": ["Cyprinus vimba", "Abramis vimba"],
    "stint": ["Salmo eperlanus", "Osmerus eperlanus"],
    "bitterling": ["Cyprinus amarus", "Rhodeus amarus", "Rhodeus sericeus"],
    "elritze": ["Cyprinus phoxinus", "Phoxinus laevis"],
    "moderlieschen": ["Leucaspius delineatus", "Leucaspius abruptus"],
    "groppe": ["Cottus gobio"],
    "schmerle": ["Cobitis barbatula", "Nemachilus barbatulus", "Noemacheilus barbatulus"],
    "steinbeisser": ["Cobitis taenia"],
    "schlammpeitzger": ["Cobitis fossilis", "Misgurnus fossilis"],
    "schneider": ["Cyprinus bipunctatus", "Alburnus bipunctatus", "Spirlinus bipunctatus"],
    "stroemer": ["Leuciscus souffia", "Telestes muticellus", "Squalius agassizii"],
    "weissflossengruendling": ["Gobio albipinnatus", "Romanogobio albipinnatus"],
    "ziege": ["Cyprinus cultratus", "Pelecus cultratus"],
    "stichling": ["Gasterosteus aculeatus"],
    "zwergstichling": ["Gasterosteus pungitius"],
    "maifisch": ["Clupea alosa", "Alosa vulgaris"],
    "finte": ["Clupea finta", "Alosa finta"],
    "stoer": ["Acipenser sturio"],
    "sterlet": ["Acipenser ruthenus"],
    "bachneunauge": ["Petromyzon planeri", "Lampetra planeri"],
    "flussneunauge": ["Petromyzon fluviatilis", "Lampetra fluviatilis"],
    "meerneunauge": ["Petromyzon marinus"],
    "edelkrebs": ["Astacus fluviatilis", "Astacus astacus"],
    "steinkrebs": ["Astacus torrentium", "Austropotamobius torrentium"],
    "signalkrebs": ["Pacifastacus leniusculus", "Astacus leniusculus"],
    "dorsch": ["Gadus callarias", "Gadus morhua"],
    "hering": ["Clupea harengus"],
    "makrele": ["Scomber scombrus", "Scomber scomber"],
    "hornhecht": ["Esox belone", "Belone vulgaris", "Belone belone"],
    "scholle": ["Pleuronectes platessa"],
    "flunder": ["Pleuronectes flesus", "Platichthys flesus"],
    "kliesche": ["Pleuronectes limanda", "Limanda limanda"],
    "steinbutt": ["Pleuronectes maximus", "Rhombus maximus", "Psetta maxima"],
    "glattbutt": ["Pleuronectes rhombus", "Rhombus laevis"],
    "seezunge": ["Pleuronectes solea", "Solea vulgaris"],
    "wittling": ["Gadus merlangus", "Merlangus merlangus"],
    "wolfsbarsch": ["Perca labrax", "Labrax lupus", "Morone labrax"],
    "meeraesche": ["Mugil chelo", "Mugil labrosus", "Mugil cephalus"],
    "aalmutter": ["Blennius viviparus", "Zoarces viviparus"],
    "koehler": ["Gadus carbonarius", "Gadus virens", "Pollachius virens"],
    "pollack": ["Gadus pollachius", "Pollachius pollachius"],
}

OK_LICENSE = re.compile(r"^(public domain|pd\b|pd-|cc0|cc by(-sa)? [0-9.]+|cc by(-sa)?$)", re.I)
BAD = re.compile(r"\b(nc|nd)\b|non-?commercial|no ?deriv", re.I)
SKIP_TITLE = re.compile(r"\.(pdf|djvu|tif|tiff|svg|webm|ogv|gif)$", re.I)


def species_list() -> list[tuple[str, str, str]]:
    src = (ROOT / "lib/data/species_catalog.dart").read_text(encoding="utf-8")
    return re.findall(r"Species\('([a-z_]+)', '([^']+)', '([^']+)'", src)


def api(params: dict) -> dict:
    params = {**params, "format": "json", "formatversion": "2"}
    url = API + "?" + urllib.parse.urlencode(params)
    for attempt in range(5):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=60) as r:
                return json.load(r)
        except Exception as e:  # noqa: BLE001
            wait = 2 ** attempt
            print(f"  api retry {attempt + 1} after error {e}; waiting {wait}s", file=sys.stderr)
            time.sleep(wait)
    raise RuntimeError(f"API failed: {url}")


def download(url: str, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    for attempt in range(5):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=120) as r:
                dest.write_bytes(r.read())
            return
        except Exception as e:  # noqa: BLE001
            wait = 2 ** (attempt + 1)
            print(f"  download retry {attempt + 1}: {e}; waiting {wait}s", file=sys.stderr)
            time.sleep(wait)
    raise RuntimeError(f"Download failed: {url}")


def strip_html(s: str) -> str:
    s = re.sub(r"<[^>]+>", "", s or "")
    return re.sub(r"\s+", " ", s).strip()


def file_info(titles: list[str], width: int) -> list[dict]:
    out = []
    for i in range(0, len(titles), 40):
        chunk = titles[i:i + 40]
        data = api({
            "action": "query",
            "titles": "|".join(chunk),
            "prop": "imageinfo",
            "iiprop": "url|size|extmetadata|mime",
            "iiurlwidth": str(width),
        })
        for page in data.get("query", {}).get("pages", []):
            infos = page.get("imageinfo") or []
            if not infos:
                continue
            ii = infos[0]
            md = ii.get("extmetadata", {})
            lic = strip_html(md.get("LicenseShortName", {}).get("value", ""))
            out.append({
                "title": page["title"],
                "license": lic,
                "licenseUrl": strip_html(md.get("LicenseUrl", {}).get("value", "")),
                "artist": strip_html(md.get("Artist", {}).get("value", "")),
                "credit": strip_html(md.get("Credit", {}).get("value", ""))[:300],
                "date": strip_html(md.get("DateTimeOriginal", {}).get("value", ""))[:80],
                "description": strip_html(md.get("ImageDescription", {}).get("value", ""))[:300],
                "mime": ii.get("mime"),
                "width": ii.get("width"),
                "height": ii.get("height"),
                "thumb": ii.get("thumburl"),
                "page": ii.get("descriptionurl"),
            })
        time.sleep(0.3)
    return out


def license_ok(lic: str) -> bool:
    return bool(lic) and bool(OK_LICENSE.search(lic.strip())) and not BAD.search(lic)


def search(q: str, limit: int = 15) -> list[str]:
    data = api({"action": "query", "list": "search", "srnamespace": "6",
                "srsearch": q, "srlimit": str(limit)})
    return [r["title"] for r in data.get("query", {}).get("search", [])]


def candidates() -> None:
    out_dir = HERE / "candidates"
    result: dict[str, list[dict]] = {}
    for sid, de, sci in species_list():
        names = [sci] + [n for n in SYNONYMS.get(sid, []) if n != sci]
        queries = []
        for n in names:
            queries.append(f'"{n}" Bloch')
        queries.append(f'"{sci}" illustration')
        queries.append(f'"{sci}" drawing')
        for n in names[1:3]:
            queries.append(f'"{n}"')
        titles: list[str] = []
        for q in queries:
            for t in search(q):
                if t not in titles and not SKIP_TITLE.search(t):
                    titles.append(t)
            time.sleep(0.3)
        infos = [i for i in file_info(titles[:40], 360) if license_ok(i["license"])]
        # Bloch zuerst, dann der Rest.
        infos.sort(key=lambda i: (0 if "bloch" in (i["title"] + i["artist"]).lower() else 1))
        infos = infos[:12]
        for n, info in enumerate(infos):
            if info["thumb"]:
                dest = out_dir / sid / f"{n:02d}.jpg"
                download(info["thumb"], dest)
                info["file"] = str(dest.relative_to(HERE))
                time.sleep(0.2)
        result[sid] = infos
        print(f"{sid}: {len(infos)} candidates from {len(titles)} hits", flush=True)
    (HERE / "candidates.json").write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding="utf-8")


def fetch() -> None:
    selection = json.loads((HERE / "selection.json").read_text(encoding="utf-8"))
    titles = [t for t in selection.values() if t]
    infos = {i["title"]: i for i in file_info(titles, 1600)}
    raw = HERE / "raw"
    credits = {}
    for sid, title in selection.items():
        if not title:
            continue
        info = infos.get(title)
        if info is None:
            print(f"{sid}: {title} not found", file=sys.stderr)
            continue
        if not license_ok(info["license"]):
            print(f"{sid}: license not allowed: {info['license']}", file=sys.stderr)
            continue
        download(info["thumb"], raw / f"{sid}.jpg")
        credits[sid] = info
        print(f"{sid}: ok ({info['license']})", flush=True)
        time.sleep(0.3)
    (raw / "credits.json").write_text(json.dumps(credits, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "candidates"
    {"candidates": candidates, "fetch": fetch}[mode]()
