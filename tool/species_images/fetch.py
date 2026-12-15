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
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
API = "https://commons.wikimedia.org/w/api.php"
UA = "KescherBuildBot/1.1 (one-off fetch of public-domain fish plates; low volume)"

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
    for attempt in range(8):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=60) as r:
                time.sleep(PAUSE)
                return json.load(r)
        except urllib.error.HTTPError as e:
            wait = _retry_after(e, attempt)
            print(f"  api retry {attempt + 1} after HTTP {e.code}; waiting {wait}s", file=sys.stderr)
            time.sleep(wait)
        except Exception as e:  # noqa: BLE001
            wait = 5 * (attempt + 1)
            print(f"  api retry {attempt + 1} after error {e}; waiting {wait}s", file=sys.stderr)
            time.sleep(wait)
    raise RuntimeError(f"API failed: {url}")


PAUSE = 0.8


def _retry_after(e: "urllib.error.HTTPError", attempt: int) -> int:
    try:
        return max(int(e.headers.get("Retry-After", "0")), 10 * (attempt + 1))
    except ValueError:
        return 10 * (attempt + 1)


def download(url: str, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    for attempt in range(5):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=120) as r:
                dest.write_bytes(r.read())
            time.sleep(PAUSE)
            return
        except urllib.error.HTTPError as e:
            wait = _retry_after(e, attempt)
            print(f"  download retry {attempt + 1}: HTTP {e.code}; waiting {wait}s", file=sys.stderr)
            time.sleep(wait)
        except Exception as e:  # noqa: BLE001
            wait = 5 * (attempt + 1)
            print(f"  download retry {attempt + 1}: {e}; waiting {wait}s", file=sys.stderr)
            time.sleep(wait)
    raise RuntimeError(f"Download failed: {url}")


def strip_html(s: str) -> str:
    s = re.sub(r"<[^>]+>", "", s or "")
    return re.sub(r"\s+", " ", s).strip()


def file_info(titles: list[str], width: int) -> list[dict]:
    out = []
    for i in range(0, len(titles), 25):
        chunk = titles[i:i + 25]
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
                "description": strip_html(md.get("ImageDescription", {}).get("value", ""))[:600],
                "mime": ii.get("mime"),
                "width": ii.get("width"),
                "height": ii.get("height"),
                "thumb": ii.get("thumburl"),
                "url": ii.get("url"),
                "page": ii.get("descriptionurl"),
            })
    return out


def license_ok(lic: str) -> bool:
    return bool(lic) and bool(OK_LICENSE.search(lic.strip())) and not BAD.search(lic)


def search(q: str, limit: int = 15, offset: int = 0) -> list[str]:
    for attempt in range(6):
        data = api({"action": "query", "list": "search", "srnamespace": "6",
                    "srsearch": q, "srlimit": str(limit), "sroffset": str(offset)})
        if "error" in data:
            print(f"  search error for {q!r}: {data['error'].get('code')}; retry", file=sys.stderr)
            time.sleep(10 * (attempt + 1))
            continue
        return [r["title"] for r in data.get("query", {}).get("search", [])]
    return []


def category_files(cat: str, depth: int = 1) -> list[str]:
    files: list[str] = []
    cont: dict = {}
    subcats: list[str] = []
    while True:
        data = api({"action": "query", "list": "categorymembers", "cmtitle": cat,
                    "cmtype": "file|subcat", "cmlimit": "500", **cont})
        for m in data.get("query", {}).get("categorymembers", []):
            (subcats if m["ns"] == 14 else files).append(m["title"])
        if "continue" not in data:
            break
        cont = {"cmcontinue": data["continue"]["cmcontinue"]}
    if depth > 0:
        for sc in subcats:
            files += category_files(sc, depth - 1)
    return files


WORK_CATEGORIES = [
    "Category:Ökonomische Naturgeschichte der Fische Deutschlands",
    "Category:Allgemeine Naturgeschichte der Fische",
    "Category:Ichthyologie, ou Histoire naturelle des poissons",
    "Category:Unsere Süßwasserfische",
]
WORK_SEARCHES = [
    'intitle:"Unsere Süßwasserfische"',
    'intitle:"Naturgeschichte der Fische"',
    'intitle:"Ichthyologie" Bloch',
    'intitle:"Die Süßwasserfische"',
    'intitle:"Süsswasserfische"',
]


def works() -> None:
    """Lädt Vorschaubilder ganzer historischer Tafelwerke (Bloch u. a.),
    damit die Tafeln den Arten von Hand zugeordnet werden können."""
    titles: list[str] = []
    for cat in WORK_CATEGORIES:
        found = category_files(cat)
        print(f"{cat}: {len(found)} files", flush=True)
        titles += [t for t in found if t not in titles]
    for q in WORK_SEARCHES:
        found: list[str] = []
        for off in range(0, 300, 100):
            page = search(q, 100, off)
            found += page
            if len(page) < 100:
                break
        print(f"{q}: {len(found)} files", flush=True)
        titles += [t for t in found if t not in titles]
    titles = [t for t in titles if not SKIP_TITLE.search(t)]
    print(f"total {len(titles)} files", flush=True)
    out_file = HERE / "works.json"
    known = {i["title"]: i for i in json.loads(out_file.read_text(encoding="utf-8"))} if out_file.exists() else {}
    new_titles = [t for t in titles if t not in known]
    for i in file_info(new_titles, 240):
        if license_ok(i["license"]):
            known[i["title"]] = i
    infos = sorted(known.values(), key=lambda i: i["title"])
    out_file.write_text(json.dumps(infos, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"metadata for {len(infos)} plates written", flush=True)
    out_dir = HERE / "works"
    started = time.time()
    for n, info in enumerate(infos):
        if time.time() - started > 35 * 60:
            print("time budget reached; run again to continue")
            break
        if info.get("thumb"):
            dest = out_dir / f"{n:04d}.jpg"
            if info.get("file") != str(dest.relative_to(HERE)) or not dest.exists():
                download(info["thumb"], dest)
            info["file"] = str(dest.relative_to(HERE))
        if n % 50 == 0:
            out_file.write_text(json.dumps(infos, ensure_ascii=False, indent=1), encoding="utf-8")
    out_file.write_text(json.dumps(infos, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"saved {len(infos)} plates")


def candidates() -> None:
    """Sammelt pro Art bis zu 12 Vorschläge. Fortsetzbar: bereits
    bearbeitete Arten in candidates.json werden übersprungen."""
    out_dir = HERE / "candidates"
    out_file = HERE / "candidates.json"
    result: dict[str, list[dict]] = {}
    if out_file.exists():
        result = json.loads(out_file.read_text(encoding="utf-8"))
    started = time.time()
    for sid, de, sci in species_list():
        if sid in result:
            continue
        if time.time() - started > 40 * 60:
            print("time budget reached, stopping (resume with next run)")
            break
        names = [sci] + [n for n in SYNONYMS.get(sid, []) if n != sci]
        ored = " OR ".join(f'"{n}"' for n in names[:4])
        queries = [f"{ored} Bloch", ored, f'"{sci}" illustration OR drawing OR plate OR Tafel']
        titles: list[str] = []
        try:
            for q in queries:
                for t in search(q, 20):
                    if t not in titles and not SKIP_TITLE.search(t):
                        titles.append(t)
            infos = [i for i in file_info(titles[:40], 360) if license_ok(i["license"])]
            infos.sort(key=lambda i: (0 if "bloch" in (i["title"] + i["artist"]).lower() else 1))
            infos = infos[:12]
            for n, info in enumerate(infos):
                if info["thumb"]:
                    dest = out_dir / sid / f"{n:02d}.jpg"
                    download(info["thumb"], dest)
                    info["file"] = str(dest.relative_to(HERE))
        except RuntimeError as e:
            print(f"{sid}: giving up for now ({e})", file=sys.stderr)
            break
        result[sid] = infos
        out_file.write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding="utf-8")
        print(f"{sid}: {len(infos)} candidates from {len(titles)} hits", flush=True)
    done = sum(1 for _ in result)
    print(f"done: {done}/{len(species_list())} species")


def fetch() -> None:
    """Lädt die ausgewählten Tafeln. Läuft ein zweites Mal dort weiter, wo der
    erste Lauf aufgehört hat, und bricht bei einer einzelnen Datei nicht ab."""
    selection = json.loads((HERE / "selection.json").read_text(encoding="utf-8"))
    titles = [t for t in selection.values() if t]
    # 1920 ist eine der festen Vorschaubreiten von Wikimedia. Andere Breiten
    # werden stark gedrosselt (HTTP 429).
    infos = {i["title"]: i for i in file_info(sorted(set(titles)), 1920)}
    raw = HERE / "raw"
    raw.mkdir(parents=True, exist_ok=True)
    credits_file = raw / "credits.json"
    credits = {}
    failed = []
    by_title: dict[str, Path] = {}  # dieselbe Tafel dient oft mehreren Arten
    for sid, title in selection.items():
        dest = raw / f"{sid}.jpg"
        if not title:
            dest.unlink(missing_ok=True)
            continue
        info = infos.get(title)
        if info is None:
            print(f"{sid}: {title} not found", file=sys.stderr)
            continue
        if not license_ok(info["license"]):
            print(f"{sid}: license not allowed: {info['license']}", file=sys.stderr)
            continue
        if dest.exists() and dest.stat().st_size > 20_000:
            print(f"{sid}: already there", flush=True)
        elif title in by_title:
            dest.write_bytes(by_title[title].read_bytes())
            print(f"{sid}: copied from {by_title[title].name}", flush=True)
        else:
            # Kleine Originale direkt laden (keine Vorschau nötig), große als 1920er Vorschau.
            small = (info.get("width") or 9999) <= 2600 and info.get("mime") == "image/jpeg"
            url = info["url"] if small and info.get("url") else info["thumb"]
            try:
                download(url, dest)
                time.sleep(8)  # Wikimedia drosselt Originale nach wenigen Abrufen je Minute
            except RuntimeError as e:
                failed.append(sid)
                print(f"{sid}: {e}", file=sys.stderr)
                continue
            print(f"{sid}: ok ({info['license']})", flush=True)
        by_title[title] = dest
        credits[sid] = info
        credits_file.write_text(json.dumps(credits, ensure_ascii=False, indent=1), encoding="utf-8")
    credits_file.write_text(json.dumps(credits, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"fetch: {len(credits)} loaded, failed: {failed}", flush=True)
    extra_candidates()


def extra_candidates() -> None:
    """Zusätzliche Suchen für Arten ohne brauchbare Tafel. request.json:
    {"extra": {"<art_id>": ["Suchbegriff", ...]}}; Ergebnis in candidates/."""
    request = json.loads((HERE / "request.json").read_text(encoding="utf-8"))
    out_file = HERE / "candidates.json"
    result = json.loads(out_file.read_text(encoding="utf-8")) if out_file.exists() else {}
    for sid, queries in request.get("extra", {}).items():
        titles: list[str] = []
        try:
            for q in queries:
                for t in search(q, 10):
                    if t not in titles and not SKIP_TITLE.search(t):
                        titles.append(t)
            infos = [i for i in file_info(titles[:50], 330) if license_ok(i["license"])][:14]
            for n, info in enumerate(infos):
                if info["thumb"]:
                    dest = HERE / "candidates" / sid / f"x{n:02d}.jpg"
                    download(info["thumb"], dest)
                    info["file"] = str(dest.relative_to(HERE))
        except RuntimeError as e:
            print(f"{sid}: extra search failed ({e})", file=sys.stderr)
            continue
        result[sid] = infos
        out_file.write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding="utf-8")
        print(f"{sid}: {len(infos)} extra candidates from {len(titles)} hits", flush=True)


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "candidates"
    {"candidates": candidates, "fetch": fetch, "works": works}[mode]()
