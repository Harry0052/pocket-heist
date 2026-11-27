# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never played by a person on a phone. | The blueprint's top risks are unreadable cones, unfair detection and fiddly route drawing. Cones are drawn by the same function that detects, guards repeat exactly, and the timeline shows every tick. But only scripted drags have tested drawing on small screens. | Run `docs/MANUAL_TEST.md` with new players. |
| 2 | Twelve heists, not the blueprint's long-term thirty; one gadget (smoke). | The release set (blueprint: 8 heists, 3 patrol patterns, one smoke gadget) is met. More heists can be added to `data/heists.json`; the report solves each. | Add heists after launch. |
| 3 | Audio has not been listened to by a person. | All sounds and the music are synthesised by code and checked only numerically. | Listen on a phone speaker and headphones; tune `tools/make_audio.py`. |
| 4 | Bundle identifier is a placeholder (`com.harry0052.pocketheist`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 5 | Only a debug-signed APK was built. | Store builds need a release keystore, and iOS needs a Mac with Xcode. | Follow `docs/EXPORT.md`. |

## P2

| # | Issue | Notes |
|---|---|---|
| 6 | "Pause/replan at checkpoints" became pause at any moment plus "Back to planning". | The route and the try count are kept; a run always replays from tick 0 (T05). |
| 7 | Wall cameras sit in the wall rim, which is drawn narrower than a square. | Their cones are drawn in full; the camera body may be partly hidden at the board's edge. |
| 8 | There is no on-screen debug overlay for state transitions (blueprint G0). | Transitions are logged (`App.state_log`) and checked by the flow test instead. |
| 9 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 10 | English only. | All text is in `data/heists.json` or the screen scripts. |

## Fixed during the build

- An alarm now passes through the RESULTS state (the blueprint's alarm/redo step) before planning again. Before, long plan-and-alarm cycles never changed state, and the soak's watchdog (rightly) couldn't tell play from a freeze.
- The 20-minute soak found a crash: going back to planning while a stopped route was waiting, then pressing PLAY again at once, let the old wait read a cleared run. Each run now carries a number, so a late wait never touches a newer run; the flow test reproduces the exact sequence.
- Pressing PLAY on the first heist dropped the tutorial state, so finishing it never marked the guide as done; caught by the flow test.
- A damaged save with a non-true/false flag crashed the save repair; caught by the save-repair test.
- The board drew its outer wall over the line of text above it; seen in the screenshots and fixed by clipping the board.
