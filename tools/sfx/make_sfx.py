"""Writes the placeholder sound effects (square wave and 2-operator FM) into game/assets/sfx."""
import math
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parents[2] / "game" / "assets" / "sfx"


def square(freq, t):
    return 1.0 if (freq * t) % 1.0 < 0.5 else -1.0


def fm(freq, ratio, index, t):
    return math.sin(math.tau * freq * t + index * math.sin(math.tau * freq * ratio * t))


def render(seconds, voice):
    """voice(t, x) gives -1..1; x runs from 0 to 1 over the sound, which also fades out."""
    count = int(RATE * seconds)
    return [voice(i / RATE, i / count) * (1.0 - i / count) for i in range(count)]


SOUNDS = {
    "cursor": render(0.04, lambda t, x: 0.25 * square(880, t)),
    "accept": render(0.12, lambda t, x: 0.3 * square(660 if x < 0.4 else 990, t)),
    "attack": render(0.15, lambda t, x: 0.5 * fm(330 - 200 * x, 1.41, 3.0, t)),
    "hit": render(0.2, lambda t, x: 0.6 * fm(110, 2.73, 6.0 * (1.0 - x), t)),
    # shop purchase: two bright metallic pings, like coins touching
    "coin": render(0.16, lambda t, x: 0.3 * fm(1320 if x < 0.35 else 1760, 3.5, 1.5 * (1.0 - x), t)),
    # closed city: short low buzz that drops a little
    "blocked": render(0.12, lambda t, x: 0.35 * square(130 - 30 * x, t)),
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, samples in SOUNDS.items():
        with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(b"".join(struct.pack("<h", int(v * 32767)) for v in samples))


if __name__ == "__main__":
    main()
