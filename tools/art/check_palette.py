# game/assets 의 모든 PNG가 16색 안에 있는지 확인한다. 반투명도 위반이다.
import sys
from pathlib import Path

from PIL import Image

from palette import MIX

ASSETS = Path(__file__).resolve().parents[2] / "game" / "assets"


def check(root):
    """위반 파일마다 첫 위반 픽셀 (파일, x, y)"""
    allowed = {c + (255,) for c in MIX.values()}
    bad = []
    for path in sorted(Path(root).rglob("*.png")):
        im = Image.open(path).convert("RGBA")
        px = im.load()
        hit = next(((x, y) for y in range(im.height) for x in range(im.width)
                    if px[x, y][3] and px[x, y] not in allowed), None)
        if hit:
            bad.append((path, *hit))
    return bad


def main(root=ASSETS):
    bad = check(root)
    for path, x, y in bad:
        print(f"{path}:{x},{y}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
