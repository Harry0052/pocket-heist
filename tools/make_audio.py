"""Renders every sound in assets/audio for Pocket Heist.

All audio is synthesised from scratch by tools/audiokit.py (no samples, no
third-party recordings, no voices), so it is original and reproducible:

    python3 tools/make_audio.py          # needs numpy, scipy, soundfile

Sound effects are 16-bit mono WAV; the music loop is stereo Ogg Vorbis. The
four layers: tap (interface, a tiny tick for each square of the route and
each tiptoe), success (the getaway), failure (the "!" warning, the alarm -
both short, never a siren) and ambience (a sneaky, pizzicato-style caper loop).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

import audiokit as ak

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
KEY = 62  # D4
fx = ak.SFX(key=KEY, voice="marimba", scale="major")
chip = ak.SFX(key=KEY + 12, voice="chip", scale="major")
hi = ak.SFX(key=KEY + 12, voice="kalimba", scale="major")
low = ak.SFX(key=KEY - 12, voice="pluck", scale="major")
bell = ak.SFX(key=KEY + 12, voice="bell", scale="major")
squeak = ak.SFX(key=KEY + 12, voice="kalimba", scale="major")

SOUNDS = {
    "tap": (low.tap(), dict(loud_db=-24)),
    "back": (low.back(), dict(loud_db=-24)),
    "toggle_on": (low.toggle(True), dict(loud_db=-24, max_len=0.25)),
    "toggle_off": (low.toggle(False), dict(loud_db=-24, max_len=0.25)),
    "boop": (low.boing(), dict(loud_db=-28, max_len=0.3)),
    "draw": (hi.tick(), dict(loud_db=-30, max_len=0.1)),
    "tick": (fx.tick(), dict(loud_db=-30, max_len=0.12)),
    "step": (low.tap(), dict(loud_db=-30, max_len=0.1)),
    "puff": (squeak.zip(), dict(loud_db=-26, max_len=0.4)),
    "go": (chip.whoosh(True), dict(loud_db=-24, max_len=0.4)),
    "warn": (chip.warning(), dict(loud_db=-24, max_len=0.5)),
    "alarm": (chip.error(), dict(loud_db=-22, max_len=0.9)),
    "escape": (bell.win(), dict(loud_db=-20, verb=0.35)),
    "swish": (squeak.zip(), dict(loud_db=-26, max_len=0.4)),
}

THEME = dict(
    bpm=96, root=50, mode="dorian", bars=16, seed=2727, prog=[0, 3, 5, 4, 0, 3, 1, 4],
    reverb=dict(decay=0.9, bright=0.55, wet_db=-15), peak_db=-7.0,
    tracks=[
        dict(type="pad", gain=-31, send=0.35, kw=dict(cutoff=1300.0)),
        dict(type="bass", pattern="bounce", gain=-18),
        dict(type="arp", inst="xylo", pattern="sparse", gain=-24, oct=1, send=0.2),
        dict(type="melody", inst="kalimba", style="sing", gain=-20, oct=1, send=0.25),
        dict(type="drums", pattern="half", gain=-34),
    ],
)


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (raw, opts) in SOUNDS.items():
        x = ak.finish_sfx(raw, **opts)
        assert np.isfinite(x).all() and len(x) > 200, name
        ak.save_wav(os.path.join(OUT, name + ".wav"), x)
        st = ak.stats(x)
        print(f"{name:16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f}")
    song = ak.Song(THEME).render()
    assert np.isfinite(song).all()
    ak.save_ogg(os.path.join(OUT, "theme.ogg"), song)
    print("theme", ak.stats(song))


if __name__ == "__main__":
    main()
