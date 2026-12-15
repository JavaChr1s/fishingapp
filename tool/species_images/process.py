#!/usr/bin/env python3
"""Stellt die geladenen Fischtafeln frei und erzeugt die App-Assets.

    python3 tool/species_images/process.py [art_id ...]

Eingabe:  tool/species_images/raw/<id>.jpg + raw/credits.json (von fetch.py).
          Die Rohbilder liegen nicht im Repo (.gitignore). Der Workflow
          „Species images“ lädt sie bei Bedarf neu (request.json ändern).
          tool/species_images/adjust.json (optionale Handkorrekturen je Art)
Ausgabe:  assets/species_images/<id>.webp   (freigestellt, Kopf zeigt nach rechts)
          assets/species_images/CREDITS.md  (Bildnachweise für Menschen)
          lib/data/species_images.g.dart    (Bildnachweise für die App)

adjust.json, alle Felder optional:
  {"hecht": {"crop": [x0, y0, x1, y1],   # Ausschnitt in Anteilen 0..1 vor dem Freistellen
             "pick": [x0, y0, x1, y1],   # Tafel mit mehreren Fischen: den Fisch in diesem Feld nehmen
             "erase": [[x0, y0, x1, y1]], # Felder mit Beschriftung, die nicht zum Fisch gehören
             "debridge": 3,              # Schrift abtrennen, die den Fisch berührt
             "max_hole": 0.001,          # Lücken über diesem Flächenanteil offen lassen (Krebsbeine)
             "flip": true,               # horizontal spiegeln (Kopf soll nach rechts zeigen)
             "threshold": 14,            # Farbabstand zum örtlichen Papierton, ab dem ein Pixel zum Fisch zählt (Standard 10)
             "keep": 1,                  # Anzahl der größten Bildteile, die erhalten bleiben
             "rotate": 90,               # nach dem Freistellen gegen den Uhrzeigersinn drehen
             "author": "Name",           # Urheber, wenn die Angabe der Quelle unbrauchbar ist
             "skip": true}}              # Art nicht verwenden
Benötigt: pillow, numpy, scipy.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
RAW = HERE / "raw"
OUT = ROOT / "assets" / "species_images"
DART = ROOT / "lib" / "data" / "species_images.g.dart"
MAX_W, MAX_H = 900, 520


def to_lab(rgb: np.ndarray) -> np.ndarray:
    """sRGB (0..255) nach CIE-Lab, damit Farbabstände der Wahrnehmung entsprechen."""
    c = rgb / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = c @ m.T / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    lab = np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)
    return lab


WORK = 1400  # längste Kante, auf der die Maske berechnet wird


def cutout(img: Image.Image, threshold: float, keep: int, pick: list[float] | None = None,
           erase: list[list[float]] | None = None, debridge: int = 0,
           max_hole: float = 0) -> Image.Image:
    """Trennt den Fisch vom Papier.

    Kupferstiche sind am Bauch oft so hell wie das Papier. Deshalb wird nicht
    gegen eine feste Papierfarbe verglichen, sondern gegen den örtlichen
    Papierton (Vergilbung, Schatten), und die gestochene Umrisslinie wird
    geschlossen und gefüllt. `pick` (Anteile x0, y0, x1, y1) wählt auf Tafeln
    mit mehreren Fischen den Fisch, der am meisten in diesem Feld liegt.
    `erase` nimmt Felder mit Beschriftung aus, `debridge` trennt Schrift ab,
    die den Fisch berührt (Wert = Strichstärke in Pixeln der Arbeitsgröße).
    Die Maske entsteht verkleinert und wird auf das volle Bild übertragen.
    """
    W, H = img.size
    scale = min(1.0, WORK / max(W, H))
    small = img.convert("RGB")
    if scale < 1:
        small = small.resize((round(W * scale), round(H * scale)), Image.Resampling.LANCZOS)
    mask = _mask(np.asarray(small, dtype=np.float64), threshold, keep, pick, erase or [], debridge, max_hole)
    alpha = Image.fromarray((mask * 255).astype(np.uint8))
    if scale < 1:
        alpha = alpha.resize((W, H), Image.Resampling.BICUBIC)
    alpha = alpha.filter(ImageFilter.GaussianBlur(max(1.0, 0.9 / scale)))
    # Kante leicht nach innen ziehen, damit kein Papiersaum stehen bleibt.
    alpha = alpha.point(lambda v: 0 if v < 96 else min(255, int((v - 96) * 255 / 120)))
    ys, xs = np.where(np.asarray(alpha) > 8)
    pad = max(6, min(H, W) // 150)
    y0, y1 = max(0, ys.min() - pad), min(H, ys.max() + pad + 1)
    x0, x1 = max(0, xs.min() - pad), min(W, xs.max() + pad + 1)
    rgba = img.convert("RGB").copy()
    rgba.putalpha(alpha)
    return rgba.crop((x0, y0, x1, y1))


def _fill(mask: np.ndarray, max_hole: float) -> np.ndarray:
    """Füllt Löcher. Mit `max_hole` (Anteil der Bildfläche) bleiben große
    Lücken offen, etwa zwischen den Beinen eines Krebses."""
    filled = ndimage.binary_fill_holes(mask)
    if not max_hole:
        return filled
    holes, n = ndimage.label(filled & ~mask)
    if n == 0:
        return filled
    sizes = ndimage.sum(np.ones_like(holes), holes, range(1, n + 1))
    big = np.isin(holes, [i + 1 for i in range(n) if sizes[i] > max_hole * mask.size])
    return filled & ~big


def _mask(rgb: np.ndarray, threshold: float, keep: int, pick: list[float] | None,
          erase: list[list[float]], debridge: int, max_hole: float) -> np.ndarray:
    h, w, _ = rgb.shape
    lab = to_lab(rgb)
    b = max(4, min(h, w) // 60)
    border = np.concatenate([lab[:b].reshape(-1, 3), lab[-b:].reshape(-1, 3),
                             lab[:, :b].reshape(-1, 3), lab[:, -b:].reshape(-1, 3)])
    paper = np.median(border, axis=0)
    # 1. Grobe Maske: alles, was deutlich kein Papier ist.
    rough = np.linalg.norm(lab - paper, axis=-1) > 30
    rough = ndimage.binary_dilation(rough, iterations=max(2, min(h, w) // 120))
    # 2. Örtlicher Papierton: Papierpixel weich verteilen, Motiv dabei auslassen.
    sigma = min(h, w) / 10
    weight = (~rough).astype(np.float64)
    support = ndimage.gaussian_filter(weight, sigma)
    local = np.stack([ndimage.gaussian_filter(lab[..., i] * weight, sigma) / np.maximum(support, 1e-3)
                      for i in range(3)], axis=-1)
    local = np.where(support[..., None] < 0.05, paper, local)
    dist = np.linalg.norm(lab - local, axis=-1)
    mask = dist > threshold
    # Rand frei halten: Seitenkanten und Bundschatten gehören nicht zum Fisch.
    m = max(3, min(h, w) // 70)
    mask[:m] = mask[-m:] = False
    mask[:, :m] = mask[:, -m:] = False
    for x0, y0, x1, y1 in erase:
        mask[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)] = False
    # 3. Feine Schraffuren verbinden, Umriss schließen.
    k = max(2, min(h, w) // 200)
    mask = ndimage.binary_closing(mask, structure=np.ones((3, 3)), iterations=k)
    # Rahmenlinien um die ganze Tafel entfernen, bevor Löcher gefüllt werden.
    labels, n = ndimage.label(mask)
    for i, sl in enumerate(ndimage.find_objects(labels), start=1):
        if sl is None:
            continue
        hh, ww = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        # Ein Rahmen ist groß, aber fast leer. Ein Fisch, der das Bild füllt, bleibt.
        if hh > 0.9 * h and ww > 0.9 * w and (labels[sl] == i).sum() < 0.2 * hh * ww:
            mask[labels == i] = False
    mask = _fill(mask, max_hole)
    mask = ndimage.binary_opening(mask, structure=np.ones((3, 3)), iterations=max(1, k // 2))
    labels, n = ndimage.label(mask)
    if n == 0:
        raise ValueError("kein Motiv gefunden")
    sizes = ndimage.sum(mask, labels, range(1, n + 1))
    if pick:
        x0, y0, x1, y1 = pick
        field = np.zeros_like(mask)
        field[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)] = True
        sizes = ndimage.sum(mask & field, labels, range(1, n + 1))
    order = np.argsort(sizes)[::-1]
    biggest = sizes[order[0]]
    if biggest == 0:
        raise ValueError("kein Motiv im gewählten Feld")
    kept = [i + 1 for i in order[:keep] if sizes[i] > biggest * 0.04]
    mask = _fill(np.isin(labels, kept), max_hole)
    if debridge:
        # Dünne Brücken zu Schriftresten kappen: schrumpfen, größtes Stück
        # behalten, innerhalb der alten Maske wieder auf die alte Kante wachsen.
        core = ndimage.binary_erosion(mask, iterations=debridge)
        labels, n = ndimage.label(core)
        if n:
            sizes = ndimage.sum(core, labels, range(1, n + 1))
            core = labels == (int(np.argmax(sizes)) + 1)
            mask = ndimage.binary_dilation(core, iterations=debridge + 1, mask=mask)
    return mask


def year_of(*texts: str) -> str:
    for t in texts:
        m = re.search(r"\b(1[5-9]\d\d|20[0-2]\d)\b", t or "")
        if m:
            return m.group(1)
    return ""


def clean_title(title: str) -> str:
    t = re.sub(r"^File:", "", title)
    t = re.sub(r"\.(jpe?g|png)$", "", t, flags=re.I)
    return t.replace("_", " ").strip()


def clean_artist(artist: str) -> str:
    a = re.sub(r"\s+", " ", artist or "").strip()
    a = re.sub(r"(?i)^(author|artist|creator)\s*:?\s*", "", a)
    a = re.sub(r"(?i)\s*\(?\s*(\d{4})\s*[-–]\s*(\d{4})\s*\)?", "", a)  # Lebensdaten
    a = re.sub(r"(?i)\bdescription\b.*$", "", a).strip(" ,;")
    if "Bloch, Marcus Elieser" in a:  # Stecher und Zeichner stehen auf der Quellseite
        return "Marcus Elieser Bloch"
    m = re.fullmatch(r"([^,;]+), ([^,;]+)", a)
    if m:
        a = f"{m.group(2)} {m.group(1)}"
    return a[:120] or "Unbekannt"


def dart_str(s: str) -> str:
    return "'" + s.replace("\\", "\\\\").replace("'", "\\'").replace("$", "\\$") + "'"


def main(only: list[str]) -> None:
    credits = json.loads((RAW / "credits.json").read_text(encoding="utf-8"))
    adjust_file = HERE / "adjust.json"
    adjust = json.loads(adjust_file.read_text(encoding="utf-8")) if adjust_file.exists() else {}
    OUT.mkdir(parents=True, exist_ok=True)
    entries = {}
    for sid, info in sorted(credits.items()):
        a = adjust.get(sid, {})
        src = RAW / f"{sid}.jpg"
        dest = OUT / f"{sid}.webp"
        if a.get("skip"):
            dest.unlink(missing_ok=True)
            continue
        if not src.exists() and not dest.exists():
            continue
        # Ohne Rohbild (liegt nicht im Repo) bleibt das vorhandene App-Bild stehen.
        if src.exists() and (not only or sid in only):
            img = Image.open(src)
            img.load()
            if "crop" in a:
                x0, y0, x1, y1 = a["crop"]
                W, H = img.size
                img = img.crop((int(x0 * W), int(y0 * H), int(x1 * W), int(y1 * H)))
            out = cutout(img, a.get("threshold", 10), a.get("keep", 1), a.get("pick"),
                         a.get("erase"), a.get("debridge", 0), a.get("max_hole", 0))
            if a.get("rotate"):
                out = out.rotate(a["rotate"], expand=True)
            if a.get("flip"):
                out = out.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            out.thumbnail((MAX_W, MAX_H), Image.Resampling.LANCZOS)
            out.save(dest, "WEBP", quality=84, method=6)
            print(f"{sid}: {out.size[0]}x{out.size[1]} {dest.stat().st_size // 1024} KB")
        with Image.open(dest) as im:
            aspect = im.size[0] / im.size[1]
        entries[sid] = {
            "author": a.get("author") or clean_artist(info.get("artist", "")),
            "work": clean_title(info["title"]),
            "year": year_of(info.get("date", ""), info.get("title", ""), info.get("description", "")),
            "license": info.get("license", ""),
            "licenseUrl": info.get("licenseUrl", ""),
            "sourceUrl": info.get("page", ""),
            "aspect": round(aspect, 3),
        }
    write_dart(entries)
    write_md(entries)


def write_dart(entries: dict) -> None:
    lines = [
        "// GENERIERT von tool/species_images/process.py – nicht von Hand bearbeiten.",
        "import '../models/species_image.dart';",
        "",
        "const Map<String, SpeciesImage> speciesImages = {",
    ]
    for sid, e in entries.items():
        lines += [
            f"  {dart_str(sid)}: SpeciesImage(",
            f"    speciesId: {dart_str(sid)},",
            f"    author: {dart_str(e['author'])},",
            f"    work: {dart_str(e['work'])},",
            f"    year: {dart_str(e['year'])},",
            f"    license: {dart_str(e['license'])},",
            f"    licenseUrl: {dart_str(e['licenseUrl'])},",
            f"    sourceUrl: {dart_str(e['sourceUrl'])},",
            f"    aspect: {e['aspect']},",
            "  ),",
        ]
    lines += ["};", ""]
    DART.write_text("\n".join(lines), encoding="utf-8")


def write_md(entries: dict) -> None:
    lines = [
        "# Bildnachweise Fischtafeln",
        "",
        "Erzeugt von `tool/species_images/process.py`. Die Tafeln stammen von Wikimedia Commons,",
        "wurden freigestellt (Hintergrund entfernt), zugeschnitten und verkleinert.",
        "Bilder mit CC-Lizenz stehen auch in dieser bearbeiteten Fassung unter derselben Lizenz.",
        "",
        "| Art | Urheber | Jahr | Lizenz | Quelle |",
        "|---|---|---|---|---|",
    ]
    for sid, e in entries.items():
        lines.append(f"| {sid} | {e['author']} | {e['year']} | {e['license']} | [{e['work']}]({e['sourceUrl']}) |")
    (OUT / "CREDITS.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main(sys.argv[1:])
