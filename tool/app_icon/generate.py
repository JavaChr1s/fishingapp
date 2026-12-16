#!/usr/bin/env python3
"""Erzeugt aus den Vorlagen in tool/app_icon/master/ alle Icon-Dateien.

Ablauf bei einer Änderung am Icon:
  1. tool/app_icon/icon.svg bearbeiten
  2. node tool/app_icon/render.js      (schreibt master/*.png)
  3. python3 tool/app_icon/generate.py (schreibt iOS, Android, Web)

iOS: alle Größen ohne Transparenz (Apple lehnt Icons mit Alphakanal ab).
Android: adaptives Icon (Vorder- und Hintergrund getrennt) ab Android 8,
dazu das klassische ic_launcher.png mit runden Ecken für ältere Geräte.
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
MASTER = Path(__file__).resolve().parent / "master"


def resized(img: Image.Image, px: int) -> Image.Image:
    return img.resize((px, px), Image.LANCZOS)


def rounded(img: Image.Image, radius_ratio: float) -> Image.Image:
    """Runde Ecken, in 4-facher Größe maskiert, damit die Kante glatt wird."""
    big = img.size[0] * 4
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), radius=int(big * radius_ratio), fill=255)
    out = img.convert("RGBA")
    out.putalpha(mask.resize(img.size, Image.LANCZOS))
    return out


def main() -> None:
    icon = Image.open(MASTER / "icon.png").convert("RGB")
    background = Image.open(MASTER / "background.png").convert("RGB")
    foreground = Image.open(MASTER / "foreground.png").convert("RGBA")
    written = []

    def save(img: Image.Image, rel: str) -> None:
        target = ROOT / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        img.save(target, optimize=True)
        written.append(rel)

    # iOS: Größen aus Contents.json, damit nichts fehlt.
    ios = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    contents = json.loads((ROOT / ios / "Contents.json").read_text())
    for entry in contents["images"]:
        px = round(float(entry["size"].split("x")[0]) * int(entry["scale"].rstrip("x")))
        save(resized(icon, px), f"{ios}/{entry['filename']}")

    # Android
    res = "android/app/src/main/res"
    for density, factor in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
        save(rounded(resized(icon, round(48 * factor)), 0.2), f"{res}/mipmap-{density}/ic_launcher.png")
        save(resized(background, round(108 * factor)), f"{res}/mipmap-{density}/ic_launcher_background.png")
        save(resized(foreground, round(108 * factor)), f"{res}/mipmap-{density}/ic_launcher_foreground.png")

    # Web-Vorschau
    save(resized(icon, 192), "web/icons/Icon-192.png")
    save(resized(icon, 512), "web/icons/Icon-512.png")
    save(resized(icon, 192), "web/icons/Icon-maskable-192.png")
    save(resized(icon, 512), "web/icons/Icon-maskable-512.png")
    save(rounded(resized(icon, 32), 0.2), "web/favicon.png")

    print(f"{len(written)} Dateien geschrieben")


if __name__ == "__main__":
    main()
