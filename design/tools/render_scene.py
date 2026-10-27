"""Render the 3D club model (scene.html) to the PNGs the pages show.

Each job is name:querystring, rendered with headless Chrome on the GPU into
site/img/<name>.png with a transparent background. The scene also returns
where each floor label points, projected from 3D; that goes to
site/img/<name>.json and the pages place their labels from it.

With no jobs it renders the two the pages use: diorama (phone, 1170 x 1100)
and diorama-web (desktop, 1600 x 1504). Needs the textures
(fetch_textures.py), Playwright and an installed Chrome.
"""
from __future__ import annotations

import argparse
import json

from playwright.sync_api import sync_playwright

from serve import SITE, serve

DEFAULT_JOBS = (
    "diorama:mode=diorama&w=1170&h=1100",
    "diorama-web:mode=diorama&w=1600&h=1504",
)
CHROME_ARGS = ["--use-angle=d3d11", "--enable-gpu", "--ignore-gpu-blocklist"]


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("jobs", nargs="*", default=DEFAULT_JOBS, help="name:querystring")
    args = ap.parse_args()
    with serve() as base, sync_playwright() as p:
        browser = p.chromium.launch(channel="chrome", args=CHROME_ARGS)
        for job in args.jobs:
            name, qs = job.split(":", 1)
            params = dict(kv.split("=") for kv in qs.split("&"))
            page = browser.new_page(viewport={"width": int(params.get("w", 1600)),
                                              "height": int(params.get("h", 1600))})
            errors: list[str] = []
            page.on("pageerror", lambda e: errors.append(str(e)))
            page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
            page.goto(f"{base}/scene.html?{qs}")
            page.wait_for_function("window.__done === true", timeout=120_000)
            page.locator("canvas").screenshot(path=str(SITE / "img" / f"{name}.png"),
                                              omit_background=True)
            anchors = page.evaluate("window.__anchors")
            if anchors:
                (SITE / "img" / f"{name}.json").write_text(json.dumps(anchors))
            print(name, "ok", anchors or "", errors[:3])
            page.close()
        browser.close()


if __name__ == "__main__":
    main()
