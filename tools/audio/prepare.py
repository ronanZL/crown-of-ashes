"""Cut, fade and normalize existing Sound masters with Python 3.12."""
from pathlib import Path
import audioop
import wave

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "builds/sound"
TARGET = ROOT / "game/assets/sound"
TARGET.mkdir(parents=True, exist_ok=True)


def prepare(source, name, start, end, peak=24000, fade=0.05, attack=0.001):
    with wave.open(str(SOURCE / source), "rb") as src:
        assert src.getparams()[:3] == (2, 2, 48000)
        src.setpos(round(start * 48000))
        data = src.readframes(round((end - start) * 48000))
    level = peak / audioop.max(data, 2)
    frame = 48000 * 4
    step = frame // 1000
    with wave.open(str(TARGET / (name + ".wav")), "wb") as dst:
        dst.setparams((2, 2, 48000, 0, "NONE", ""))
        for i in range(0, len(data), step):
            gain = min(1.0, (i + step) / (attack * frame), (len(data)-i) / (fade * frame))
            dst.writeframesraw(audioop.mul(data[i:i + step], 2, level * gain))


if __name__ == "__main__":
    # Boundaries were checked against the recording, not the requested cue sheet.
    fx = "music-12s-21f7ecf0b25b.wav"
    for args in [("sword", 0, 1.16), ("axe", 1.19, 2.48), ("bow", 6.04, 6.98),
                 ("fist", 8.39, 8.9), ("button", 9.59, 9.89, 9500), ("glint", 10.79, 12, 17000)]:
        prepare(fx, *args)
    prepare("music-1.5s-799fb5186f5d.wav", "blast", 0, 1.5)
    prepare("music-48s-407ba0c7971b.wav", "embers", 0, 48, 20000, 1.25, 0.075)
    prepare("music-60s-f6035fecb039.wav", "march", 0, 60, 20000, 0.5, 0.025)
    prepare("music-18s-c305bf5ebb89.wav", "river", 0, 18, 13000, 0.5, 0.5)
    for index, route in enumerate("abcs"):
        prepare("music-96s-3d2e46cba601.wav", "ending_" + route,
                24 * index, 24 * (index + 1), 20500, 0.28, 0.01)
