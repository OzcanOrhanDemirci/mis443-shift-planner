# Design concept: Hasır

A visual concept for the planner's interface, made for the MIS443 Applied AI
in Business course assignment (İzmir Bakırçay University, Fall 2026): a
desktop page for the manager's weekly plan and a phone screen for "who is
where" on the floors. It is a concept for a course project, not a product
design. These are static pages, not the app; the app's UI is built on this
concept later.

![Desktop weekly plan and phone "Kim nerede" screen](preview/overview.jpg)

## Why this design language

The scenario's beach club is fictional; no real venue, name, photo or data is
used. So the concept makes its own place instead of showing one: a 3D model of
a generic three-floor club with straw, thatch, plaster and wood textures, an
Aegean palette, and the staff shown on their floors (morning gold, evening
navy, owner terracotta). In a real deployment the venue's own photos, floor
plan and data would take the model's place.

The figures on the pages (hours, open shifts, names, the pending request) are
sample content for the layout, not engine output.

## Files

| Path | Contents |
|---|---|
| `site/web.html` | Desktop: weekly plan, KPIs, roster table, pending request, coverage |
| `site/m.html` | Phone: who is where now, hour slider, people per floor |
| `site/scene.html` | The 3D club model (three.js), rendered to `site/img/` |
| `site/img/` | Committed renders of the model and the label anchors the pages read |
| `site/tex/` | Textures, **not committed**: `tools/fetch_textures.py` downloads them |
| `tools/` | Fetch, render and preview scripts |
| `preview/` | Screenshots of both pages |

## Rebuild

Python 3.10+ with `pip install playwright pillow`, and Chrome installed (the
scripts drive the installed Chrome, on the GPU through Direct3D 11; made on
Windows 11).

```bash
cd design/tools
python fetch_textures.py   # 7 materials, ~85 MB into site/tex
python render_scene.py     # site/img/diorama*.png and *.json
python make_previews.py    # preview/*.jpg
```

To open the pages, serve the folder (`python -m http.server -d design/site`)
and visit `/web.html` or `/m.html`; the page backgrounds need the textures.

## Licenses

- **Textures:** [ambientCG](https://ambientcg.com), CC0 1.0: Wicker008A,
  Wicker013, ThatchedRoof001A, Ground097, Plaster001, Wood049, WoodFloor040.
  The renders and previews are made from them.
- **Fonts:** Fraunces, Bricolage Grotesque and JetBrains Mono, SIL Open Font
  License 1.1, loaded from Google Fonts (not bundled).
- **three.js** 0.160.0, MIT, loaded from jsDelivr (not bundled).
- The pages, scripts, renders and previews fall under the repository's MIT
  license.
