# game/assets 의 모든 PNG가 16색 안에 있는지 확인한다. 반투명도 위반이다.
# 이름에 _dark_ 가 든 맵만 명도 0.7을, _dim_ 이 든 파일만 0.4를 곱한 16색을 쓴다.
import sys
from pathlib import Path

from PIL import Image

from palette import MIX, scaled

ASSETS = Path(__file__).resolve().parents[2] / "game" / "assets"


def check(root):
    """위반 파일마다 첫 위반 픽셀 (파일, x, y)"""
    bright = {c + (255,) for c in MIX.values()}
    dark = {scaled(c) + (255,) for c in MIX.values()}
    dim = {scaled(c, 0.4) + (255,) for c in MIX.values()}
    bad = []
    for path in sorted(Path(root).rglob("*.png")):
        im = Image.open(path).convert("RGBA")
        px = im.load()
        allowed = dark if "_dark_" in path.name else dim if "_dim_" in path.name else bright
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
