# Pocket Heist

**[Play it in your browser](https://harry0052.github.io/pocket-heist/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original stealth puzzle game for phones, built with **Godot 4.7** and
GDScript.

Each heist is a small overhead map: a vault room, guards on patrol, cameras
sweeping the halls, a treasure and an exit. First you **plan**: drag from the
little thief to draw a route square by square, and add waits where you need
them. Then press **PLAY** and watch it unfold, one tick at a time.

Guards walk the same patrol every time, and their sight is the red cone.
Cameras sweep the gold cone, but they only notice movement: stand still and
the thief freezes under a cardboard box. A timeline under the board shows
where everyone will be on any tick, and a red ring warns if your plan would be
seen there. Seen for one tick, a "!" warns you. Seen two ticks in a row, the
alarm goes off and you're back to planning with your route kept. Nothing is
ever lost.

There are twelve heists in three sets (Toy Town, The Museum, Grand Vault)
with back-and-forth guards, guards walking loops, guards that stand and turn,
cameras, and smoke bombs that hide you for five ticks. Earn three stars per
heist: escape, take every coin, and do it within three tries without the
hint. Every treasure goes on the trophy wall of your cardboard hideout.

Portrait only, and fully offline. There are no accounts, ads, analytics,
purchases or links.

| Pocket Heist | Draw your route | Check every tick | Sneak past the guards | Freeze in a box | Smoke bombs | Grab it and go | Twelve heists | Your trophy wall |
|---|---|---|---|---|---|---|---|---|
| ![](store/screenshots/01_pocket_heist.png) | ![](store/screenshots/02_draw_your_route.png) | ![](store/screenshots/03_check_every_tick.png) | ![](store/screenshots/04_sneak_past_the_guards.png) | ![](store/screenshots/05_freeze_in_a_box.png) | ![](store/screenshots/06_smoke_bombs.png) | ![](store/screenshots/07_grab_it_and_go.png) | ![](store/screenshots/08_twelve_heists.png) | ![](store/screenshots/09_your_trophy_wall.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:**
  - Automated tests of the rules:
    - a route can't cross walls (T01);
    - guards move one square per tick on a fixed, repeating schedule (T02);
    - sight is exactly the drawn cone: one function draws it and detects with it, and walls and smoke block it (T03);
    - one tick in sight warns and two set off the alarm, and the plan is kept (T04);
    - every PLAY replays the schedules from tick 0 (T05);
    - every heist is won by its stored reference route, taking every coin (T06);
    - cameras only notice movement, bumping into guards, smoke, stars and unlocks, save repair, random routes.
  - A content report that solves every heist from scratch. It proves every coin can be taken, that the plain walk gets caught wherever timing matters, and that smoke heists need their smoke.
  - An automated play-through with a real finger drawing the route, at four portrait screen sizes, with larger text and on a simulated notched phone. It covers:
    - the first heist;
    - a plain walk caught by a camera, then replanned;
    - pause, and the app sent to the background;
    - the heist map, the hideout and the settings.

    On every screen it checks that no text is smaller than 16 px, that all text has enough contrast, that every button is at least 48 px, and that nothing leads outside the game.
  - A 20-minute random-input soak.
  - A debug Android build.

  Numbers and raw evidence are in [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:**
  - Play by real people on a physical phone.
  - How the sound actually sounds.

  See [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md).
- **Needs you:** developer accounts, signing keys, a final bundle identifier and the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

- **Plan.**
  - Drag from the end of your route (the thief at first) to draw it, one square at a time.
  - Drag back over it, or tap Undo, to take steps off; the bin clears it.
  - Wait adds a pause where you are.
  - Walls can't be crossed, and a plan can be up to 40 ticks.
- **Check.**
  - Drag the timeline to see every guard and camera on any tick, with the thief's planned spot.
  - A red ring means they'd see you there.
  - Dashed lines show the guards' patrols.
- **Play.**
  - The thief follows the route one tick at a time.
  - Seen for one tick: "!". Seen two ticks in a row, or walking into a guard: the alarm, and you're back to planning with the route kept and the "!" marking the spot.
  - Cameras only notice movement; standing still, the thief hides under a box.
- **Smoke** (some heists): tap Smoke, then a square on your route. When the thief gets there, a cloud hides the 3 x 3 squares around it for five ticks.
- **Stars:** one for escaping with the treasure, one for every coin too, one for doing it within three tries without the hint (after two alarms, the eye button shows a safe route).
- **Settings:**
  - music and sound volumes;
  - vibration;
  - reduce motion (no slides, puffs or red flash);
  - larger text;
  - reset progress.

## Run it

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build).
2. Open `project.godot` in the editor and press Play, or from a terminal:

```bash
godot --path .
```

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The second command exits non-zero if any test fails. The automated
play-through needs a display (use `xvfb-run` on a headless box):

```bash
tools/run_bot.sh bot_smoke.gd /tmp/heist-shots 390x844
```

`tools/collect_evidence.sh` runs everything and refreshes `docs/evidence/`.
`tools/make_test_report.py` then rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, the heist map, a heist, the hideout
scripts/core/           boot, palette, content loading, the save model
scripts/game/           the map and schedules (guards, cameras, sight), the route player and judge, a solver, progress
scripts/ui/             screens and the drawings (tiles, cones, guards, cameras, the thief and its box, trophies)
kit/                    shared foundation: save file, audio, screen flow, clock, widgets, test tools
data/                   heists.json (the twelve heists with their reference routes, sets, tuning)
assets/                 fonts (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (heist report, audio, icons, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

`scripts/game/` holds every rule with no nodes. Every run is a fresh replay
of the route from tick 0, and the screen draws each cone with the very
function the rules use to see.

## Making heists

- Heists are drawn as text in `data/heists.json`, with guards' patrol paths and cameras' sweeps.
- Run the report to solve the heist:

```bash
godot --headless --path . --script res://tools/heist_report.gd -- --print
```

- The `--print` option prints a reference route to store as the heist's `solution`.
- Sound is rendered by `tools/make_audio.py`, and icons by `tools/make_icons.gd`.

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

Game design, heists, code, art and audio in this repository are original to
this project. See [LICENSE.md](LICENSE.md) for terms and third-party notices:
the Godot Engine, and the Nunito and Lilita One fonts under the SIL Open Font
License. The design brief this was built from is kept as
[GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
