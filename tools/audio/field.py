"""Trim the M13 Sound recordings; leave the original masters untouched."""
from prepare import prepare

if __name__ == "__main__":
    footsteps = "music-18s-a11dd8ff47b6.wav"
    horse = "music-9s-e177f8f4dd96.wav"
    for clip in [
        ("stone", .73, .95, 5500), ("wood", 2.22, 2.46, 5400),
        ("grass", 3.01, 3.32, 4700), ("armor", 4.57, 4.92, 5800),
        ("equip", 7.55, 8.35, 7200), ("cursor", 8.99, 9.11, 2650),
        ("dismiss", 10.51, 10.85, 6300), ("reward", 11.96, 12.72, 6700),
        ("warning", 13.48, 14.06, 7900), ("wing", 16.47, 17.36, 3900),
    ]:
        prepare(footsteps, *clip)
    for clip in [("hoof", .28, .57, 6100), ("splash", 4.28, 4.71, 5900), ("snort", 6.86, 8.21, 3400)]:
        prepare(horse, *clip)
    prepare("music-15s-d856738b28e5.wav", "fire", 0, 14.68, 12500, .27, .27)
