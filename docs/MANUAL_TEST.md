# Manual test plan (physical devices)

Automated tests cover the rules, the save file and a scripted play-through.
They cannot judge feel, sound or real fingers. Run this list on real
hardware before publishing. Mark each line PASS / FAIL and note the device.

## First launch

- [ ] A fresh install starts with no network connection and reaches the home screen, in portrait.
- [ ] Nothing important sits under the notch, the camera hole or the rounded corners.
- [ ] Give the phone to three people who haven't seen the game and say nothing. Note whether each one draws a route and escapes the first heist without help.

## Planning (the blueprint's top risks)

- [ ] Drawing with a finger is easy: the route follows square by square, and dragging back takes steps off. Nothing is drawn through a wall.
- [ ] The cones are readable on a small phone: red for guards, gold dashed for cameras.
- [ ] The timeline is discovered and understood; the red ring makes the danger clear.
- [ ] Wait counts on the route make sense.
- [ ] The smoke bomb is easy to place and see.

## Playing

- [ ] The thief's moves, the guards' steps and the "!" are easy to follow at the default speed.
- [ ] Every alarm feels fair: the message says who saw you, and the "!" on the route shows where.
- [ ] The cardboard box when standing still in a camera's view is noticed, and it's funny.
- [ ] The hint appears after two alarms and shows a route that works.
- [ ] Each heist's solution feels fair once found. Note any heist people give up on.

## Interruptions

- [ ] Mid-plan, press the home button, then come back: the route is exactly as it was.
- [ ] Swipe the app away and open it again: the same (CONTINUE, the map, the heist).
- [ ] Take a phone call (or set an alarm) during PLAY: nothing is stuck.
- [ ] Android back button: it pauses a heist, closes dialogs, and leaves from home.

## Settings

- [ ] Music and sound volumes work separately, and stay after a restart.
- [ ] Reduce motion: no sliding between squares, smoke doesn't swirl, no red flash on an alarm.
- [ ] Reset progress asks to confirm, clears stars and plans, and keeps the settings.
- [ ] There is no link, store page, share sheet, web view or ad anywhere.

## Sound

- [ ] Listen to every sound on a phone speaker and on headphones: the alarm is short and never a siren.
- [ ] The music loops without a click.

## Performance

- [ ] Smooth on a low-end Android phone (2 GB RAM), including dragging the timeline quickly.
- [ ] Twenty minutes of play: the phone doesn't get warm, and memory stays flat.
