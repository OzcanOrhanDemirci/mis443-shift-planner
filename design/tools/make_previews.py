"""Screenshot the two design pages and write the preview JPGs.

web.html is shot at 1440 x 900 CSS px, device scale 2, full page; m.html at
390 x 844, scale 3 (an iPhone-size screen), viewport only. Writes
design/preview/desktop.jpg, phone.jpg and overview.jpg (the desktop hero and
the phone side by side). Needs the textures (fetch_textures.py), Playwright,
Pillow and an installed Chrome.
"""
from __future__ import annotations

import io
from pathlib import Path

from PIL import Image
from playwright.sync_api import sync_playwright

from serve import serve

PREVIEW = Path(__file__).resolve().parents[1] / "preview"
SHOTS = {  # page, viewport, device scale, full page
    "desktop": ("web.html", (1440, 900), 2, True),
    "phone": ("m.html", (390, 844), 3, False),
}
DESKTOP_WIDTH = 1440  # px kept in desktop.jpg
OVERVIEW_WIDTH = 2400
HERO_HEIGHT = 1700  # px of the 2x desktop shot shown in the overview
GAP = 120
BACKDROP = (226, 220, 210)
QUALITY = 84


def shoot() -> dict[str, Image.Image]:
    shots = {}
    with serve() as base, sync_playwright() as p:
        browser = p.chromium.launch(channel="chrome", args=["--use-angle=d3d11", "--enable-gpu"])
        for name, (page_name, (w, h), scale, full) in SHOTS.items():
            ctx = browser.new_context(viewport={"width": w, "height": h}, device_scale_factor=scale)
            page = ctx.new_page()
            errors: list[str] = []
            page.on("pageerror", lambda e: errors.append(str(e)))
            page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
            page.goto(f"{base}/{page_name}", wait_until="networkidle")
            page.evaluate("document.fonts.ready")
            page.wait_for_function("window.__ready === true", timeout=30_000)
            page.wait_for_timeout(600)
            shots[name] = Image.open(io.BytesIO(page.screenshot(full_page=full))).convert("RGB")
            print(name, shots[name].size, errors[:3])
            ctx.close()
        browser.close()
    return shots


def scaled(im: Image.Image, width: int) -> Image.Image:
    return im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)


def overview(desktop: Image.Image, phone: Image.Image) -> Image.Image:
    hero = desktop.crop((0, 0, desktop.width, HERO_HEIGHT))
    side = phone.resize((round(phone.width * HERO_HEIGHT / phone.height), HERO_HEIGHT), Image.LANCZOS)
    canvas = Image.new("RGB", (GAP + hero.width + GAP + side.width + GAP, HERO_HEIGHT + 2 * GAP), BACKDROP)
    canvas.paste(hero, (GAP, GAP))
    canvas.paste(side, (GAP + hero.width + GAP, GAP))
    return scaled(canvas, OVERVIEW_WIDTH)


def main() -> None:
    shots = shoot()
    PREVIEW.mkdir(exist_ok=True)
    out = {
        "desktop": scaled(shots["desktop"], DESKTOP_WIDTH),
        "phone": shots["phone"],
        "overview": overview(shots["desktop"], shots["phone"]),
    }
    for name, im in out.items():
        path = PREVIEW / f"{name}.jpg"
        im.save(path, quality=QUALITY, optimize=True, progressive=True)
        print(path.name, im.size, path.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
