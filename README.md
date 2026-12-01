# Rooftop Republic

**[Play it in your browser](https://harry0052.github.io/rooftop-republic/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original collection-and-building mobile game built with **Godot 4.7** and
GDScript.

The street below is no place to live, so the city grows on the rooftops. Drag
homes, gardens, shops, water towers and cafes onto the roofs, draw bridges
from roof to roof, and watch the first commuters cross each new bridge. A
house is happy with a route to the Commons (where the stairs come up), a
garden, water and somewhere to eat nearby. Shops earn from every resident with
a route; a building cut off from the Commons earns nothing and nobody is happy
there. Complete the Old Quarter and Canal Heights, where wide gaps need steel
cables.

Portrait, fully offline. No accounts, ads, analytics or purchases.

| Home | First bridge | Drag to build | A happy house | District complete | Old Quarter | Close up | Canal Heights |
|---|---|---|---|---|---|---|---|
| ![Home](store/screenshots/01_home.png) | ![Bridge](store/screenshots/02_first_bridge.png) | ![Build](store/screenshots/03_drag_to_build.png) | ![House](store/screenshots/04_happy_house.png) | ![Complete](store/screenshots/05_district_complete.png) | ![Old Quarter](store/screenshots/06_old_quarter.png) | ![Close up](store/screenshots/07_close_up.png) | ![Canal Heights](store/screenshots/08_canal_heights.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:** automated tests of the city rules (placing, bridges,
  routes, happiness, income, quests, district goals, the daily gift, time away,
  save repair) including 6,000 random actions; tests that touches land where
  things are drawn at every zoom; an automated play-through that drives every
  screen with real touch input (drags, taps, a two-finger pinch) at four screen
  sizes, with larger text, and on a notched phone; a 20-minute random-input
  soak; a balance report in which a reference player finishes the game; and a
  debug Android build. Numbers and raw evidence are in
  [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:** play on a physical phone or tablet (how dragging a
  card or a bridge feels under a real thumb), frame rate on real hardware, and
  how the sound actually sounds (it is synthesised by code and has not been
  listened to by a person). See [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md).
- **Needs you:** developer accounts, signing keys, a final bundle identifier and
  the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

- **Build:** drag a card from the bottom of the screen onto a free roof cell
  (free cells light up while you drag), or tap a card and then a cell. Only
  roofs with a route to the Commons can be built on.
- **Bridge:** drag from a roof with a route to the roof beside it. The roofs it
  could join light up; the bridge previews in teal. Wide gaps (two tiles) need
  steel cables, which the third quest unlocks.
- **Collect:** tap a shop, a cafe or the street market on the Commons when it
  shows a coin bubble.
- **Look:** tap a house to see its happiness and the four reasons; tap a
  bridge to see what taking it down would cut off; tap the goal line for the
  district's objectives, the coins for the economy. Pinch to zoom.
- **Nothing is lost:** a refused action never spends anything; demolishing or
  taking a bridge down gives half its price back.

### Happiness

Every house starts at 20 and gets 20 for each reason it has, up to 100:

| Reason | Comes from |
|---|---|
| A route | a chain of bridges to the Commons |
| Green | a Garden on its roof or one bridge away |
| Water | a Water Tower on its roof or one bridge away |
| Food | a Shop or Cafe on its roof or one bridge away |

### Districts, quests and rewards

| Goal | Reward |
|---|---|
| Quest "First commute": build a bridge | 15 coins |
| Quest "Happy homes": 6 residents at 70+ | 20 coins, Water Tower |
| Quest "Open for business": collect 40 coins from shops | 10 coins, steel cables |
| Old Quarter: 6 roofs reached, 5 houses, all with a route, average 70 | 40 coins, Cafe, Canal Heights opens |
| Canal Heights: 7 roofs reached, 6 houses, all with a route, average 80 | 60 coins |

Each reward is paid once. There is also a daily gift of 25 coins.

## Run it

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build).
2. Open `project.godot` in the editor and press Play, or from a terminal:

```bash
godot --path .
```

On a desktop the mouse acts as a single finger.

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The second command exits non-zero if any test fails. Run a subset with
`-- --only=<text>`, for example `-- --only=test_city`.

The automated play-through needs a display (use `xvfb-run` on a headless box):

```bash
tools/run_bot.sh bot_smoke.gd /tmp/rooftop-shots 390x844
```

It writes screenshots and a `report.json` to the output folder and exits
non-zero on any failure or engine error. `tools/collect_evidence.sh` runs
everything and refreshes `docs/evidence/`; `tools/make_test_report.py` then
rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, city (thin wrappers around scripts/ui)
scripts/core/           boot, palette, content loading, the save model
scripts/game/           the city rules and the reference player (no rendering code)
scripts/ui/             screens, the isometric city view, HUD, catalog, sheets, panels, drawing
kit/                    shared foundation: save file, audio, screen flow, clock, widgets, test tools
data/                   tuning.json, districts.json, buildings.json, quests.json
assets/                 font (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (audio, icons, balance report, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

How the blueprint's subsystems map to code:

| Subsystem | Where |
|---|---|
| RoofGrid | `data/districts.json`; `City.roofs`, `free_cells`, `can_place`, `place` |
| BuildingData | `data/buildings.json`; `City.type_def` |
| BridgeGraph | `data/districts.json` (links); `City.can_bridge`, `build_bridge`, `remove_bridge` |
| ConnectivityCheck | `City.reached` (routes to the Commons over built bridges) |
| CitizenHappiness | `City.happiness`, `stats` |
| EconomyClock | `City.advance` (earnings, capped time away), `collect`, `collect_market`, `claim_daily` |
| DistrictSave | `Progress` (defaults, version) and `City.repair` (validates and repairs a loaded save) |

The rules never touch nodes or the clock: `scripts/game/city.gd` is told what
time it is and what the player did, and changes the saved city in place. The
one mapping between the district and the screen lives in `CityView`
(`to_screen`, `to_plane`, `pick`), so what is touched is what is drawn at any
zoom.

## Tuning and content

- All balance numbers live in `data/tuning.json`; prices and income in
  `data/buildings.json`; roofs, bridges and district goals in
  `data/districts.json`; quests in `data/quests.json`.
- After changing any of them, check that the game can still be finished and how
  long it takes:

```bash
godot --headless --path . --script res://tools/city_report.gd
```

  It plays the whole game with the reference player (straight through, and in
  short visits hours apart) and rewrites `docs/city_report.txt`.
- Sound is rendered by `tools/make_audio.py` (needs `numpy`, `scipy`,
  `soundfile`). Icons are rasterised from `icon.svg` by `tools/make_icons.gd`.

## Browser preview

The playable page linked at the top is the game's real web export (Godot,
single-threaded, so it runs on plain static hosting) inside a phone-frame page.
It lives on the `gh-pages` branch and is served by GitHub Pages. To rebuild it:

```bash
tools/make_web_preview.sh /tmp/preview
```

Then commit the contents of that folder to `gh-pages`. Progress in the browser
is saved in the browser's own storage.

## Credits and licences

Game design, code, art and audio in this repository are original to this
project. See [LICENSE.md](LICENSE.md) for terms and third-party notices
(Godot Engine, and the Outfit font under the SIL Open Font License). The
design brief this was built from is kept as [GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
