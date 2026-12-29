import wave
from pathlib import Path

import pytest

SFX = Path(__file__).resolve().parents[2] / "game" / "assets" / "sfx"


@pytest.mark.parametrize("name", ["cursor", "accept", "attack", "hit", "coin", "blocked"])
def test_wav(name):
    with wave.open(str(SFX / f"{name}.wav"), "rb") as w:
        assert w.getnchannels() == 1
        assert w.getframerate() == 22050
        assert 0 < w.getnframes() / w.getframerate() < 0.3
