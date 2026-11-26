"""Renders every sound in assets/audio for Rooftop Republic.

All audio is synthesised from scratch by tools/audiokit.py (no samples, no
third-party recordings), so it is original and reproducible:

    python3 tools/make_audio.py          # needs numpy, scipy, soundfile

Sound effects are 16-bit mono WAV; the music loop is stereo Ogg Vorbis.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

import audiokit as ak

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
KEY = 72  # C5 - the evening tune is in C major, so every chime agrees with the music
fx = ak.SFX(key=KEY, voice="xylo", scale="major")
low = ak.SFX(key=KEY - 12, voice="pizz", scale="major")
bell = ak.SFX(key=KEY, voice="bell", scale="major")


def mono(parts):
    return ak._mono(parts)


SOUNDS = {
    # --- interface (tap layer)
    "tap": (low.tap(), dict(loud_db=-19)),
    "back": (low.back(), dict(loud_db=-19)),
    "toggle_on": (low.toggle(True), dict(loud_db=-19, max_len=0.25)),
    "toggle_off": (low.toggle(False), dict(loud_db=-19, max_len=0.25)),
    "pop": (fx.pop(1), dict(loud_db=-20, max_len=0.2)),
    "swoosh": (fx.whoosh(True), dict(loud_db=-20, max_len=0.5)),
    # --- building (success layer)
    "build": (mono([(fx.stamp(), 0.0, -1.0), (fx.mallet(2), 0.04, -4.0), (fx.mallet(4), 0.1, -6.0)]), dict(loud_db=-17, max_len=0.5)),
    "bridge": (mono([(fx.mallet(0), 0.0, 0.0), (fx.mallet(2), 0.08, 0.0), (fx.mallet(4), 0.16, 0.0), (bell.chime(4), 0.26, -3.0)]), dict(loud_db=-16, max_len=1.0, verb=0.2)),
    "coin": (bell.coin(), dict(loud_db=-17, verb=0.12)),
    "gift": (bell.unlock(), dict(loud_db=-16, verb=0.25)),
    "quest": (bell.success(), dict(loud_db=-15, verb=0.25)),
    "district": (bell.win(), dict(loud_db=-15, verb=0.3)),
    # --- taking things down and refusals (failure layer: gentle)
    "unbridge": (mono([(low.back(), 0.0, 0.0), (fx.thud(), 0.06, -4.0)]), dict(loud_db=-18, max_len=0.5)),
    "demolish": (mono([(fx.crumble(), 0.0, 0.0), (fx.thud(), 0.02, -3.0)]), dict(loud_db=-18, max_len=0.6)),
    "nope": (low.error(), dict(loud_db=-22, max_len=0.3)),
}

# Ambience layer: an unhurried evening tune over the rooftops.
THEME = dict(
    bpm=88, root=48, mode="major", bars=16, seed=909, prog=[0, 5, 3, 4, 0, 5, 1, 4],
    reverb=dict(decay=1.6, bright=0.5, wet_db=-10), peak_db=-5.0,
    tracks=[
        dict(type="pad", gain=-25, send=0.45, kw=dict(cutoff=1300.0)),
        dict(type="bass", pattern="rootfifth", gain=-15),
        dict(type="arp", inst="xylo", pattern="broken8", gain=-20, oct=1, send=0.3),
        dict(type="melody", inst="bell", style="calm", gain=-19, oct=1, send=0.35),
        dict(type="drums", pattern="shaker", gain=-23),
    ],
)


def main():
    os.makedirs(OUT, exist_ok=True)
    print(f"{'sound':16s} {'sec':>5s} {'peak':>7s} {'rms':>7s} {'centroid':>9s}")
    for name, (raw, opts) in SOUNDS.items():
        x = ak.finish_sfx(raw, **opts)
        assert np.isfinite(x).all() and len(x) > 200, name
        ak.save_wav(os.path.join(OUT, name + ".wav"), x)
        st = ak.stats(x)
        print(f"{name:16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f} {st['centroid_hz']:9d}")
    song = ak.Song(THEME).render()
    assert np.isfinite(song).all()
    ak.save_ogg(os.path.join(OUT, "theme.ogg"), song)
    st = ak.stats(song)
    print(f"{'theme (music)':16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f} {st['centroid_hz']:9d}")


if __name__ == "__main__":
    main()
