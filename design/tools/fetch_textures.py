"""Fetch the ambientCG textures the design pages use (CC0, ambientcg.com).

They are not committed: at 2K they are about 100 MB. Each material's 2K JPG
zip is downloaded and its colour, normal (OpenGL) and roughness maps are kept
as design/site/tex/<id>/{color,normal,rough}.jpg, the paths scene.html,
web.html and m.html load. Materials already on disk are skipped; --force
downloads them again.
"""
from __future__ import annotations

import argparse
import io
import urllib.request
import zipfile

from serve import SITE

TEX = SITE / "tex"
MATERIALS = (
    "Wicker008A",  # page panels, pergola roof
    "Wicker013",  # woven strip on the web page
    "ThatchedRoof001A",  # parasol thatch
    "Ground097",  # sand, sea ripples
    "Plaster001",  # page background, terraces and walls
    "Wood049",  # poles, pergola, bar and tables
    "WoodFloor040",  # middle-floor deck
)
MAPS = {"_Color.": "color", "_NormalGL.": "normal", "_Roughness.": "rough"}
URL = "https://ambientcg.com/get?file={id}_2K-JPG.zip"
HEADERS = {"User-Agent": "Mozilla/5.0 (vardiya design fetch)"}


def fetch(material: str) -> list[str]:
    req = urllib.request.Request(URL.format(id=material), headers=HEADERS)
    with urllib.request.urlopen(req, timeout=120) as resp:
        archive = zipfile.ZipFile(io.BytesIO(resp.read()))
    dst = TEX / material
    dst.mkdir(parents=True, exist_ok=True)
    kept = []
    for name in archive.namelist():
        for key, short in MAPS.items():
            if key in name and name.lower().endswith(".jpg"):
                (dst / f"{short}.jpg").write_bytes(archive.read(name))
                kept.append(short)
    missing = set(MAPS.values()) - set(kept)
    if missing:
        raise RuntimeError(f"{material}: zip has no {', '.join(sorted(missing))} map")
    return sorted(kept)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--force", action="store_true", help="download materials already on disk")
    args = ap.parse_args()
    for material in MATERIALS:
        have = all((TEX / material / f"{m}.jpg").exists() for m in MAPS.values())
        if have and not args.force:
            print(f"{material}: on disk")
            continue
        print(f"{material}: {', '.join(fetch(material))}")


if __name__ == "__main__":
    main()
