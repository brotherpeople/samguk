# 컷씬 그림: tools/art/src 의 원본(1344×756)을 416×224, 16색 MIX로 줄인다. export.py 가 부른다.
# 색마다 "팔레트 두 색과 섞는 비율"을 고르고 4×4 Bayer 질서 디더링으로 섞는다.
# 거리는 Oklab에서 밝기 차와 색조 차를 따로 잰다. 채도가 낮은 점(쇠갑옷, 하늘, 물)은 초록으로 가지 않는다.
from itertools import combinations_with_replacement
from pathlib import Path

from PIL import Image

from palette import MIX

SRC = Path(__file__).resolve().parent / "src"
SIZE = (416, 224)
# crop: 원본에서 쓰는 범위(왼, 위, 오른, 아래). 1.857:1에 맞춰 세로 32픽셀을 덜어 낸다
CUTS = {n: {"src": SRC / f"cutscene_{name}.jpeg", "crop": (0, top, 1344, top + 724), "touch": None}
        for n, name, top in ((1, "1_hanseong", 16), (2, "2_gogugwon", 10), (3, "3_sagi", 12), (4, "4_retreat", 20))}

BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
HUE = 2.0       # 밝기 차에 견준 색조 차의 무게
SPREAD = 0.45   # 섞는 두 색이 멀수록 매기는 벌점(크면 점무늬가 잔잔해진다)
GREEN = 0.004   # 무채색에 가까운 점이 G, g, l 을 쓸 때의 벌점
OLIVE = 0.002   # 같은 점이 H(올리브 기가 도는 회색)를 쓸 때의 벌점
COOL = 0.025    # 푸른 기가 도는 회색(물, 하늘, 쇠)을 파랑 쪽으로 미는 양


def oklab(c):
    r, g, b = (v / 255 / 12.92 if v <= 10 else ((v / 255 + 0.055) / 1.055) ** 2.4 for v in c)
    l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


LAB = {k: oklab(c) for k, c in MIX.items()}


def plan(colour):
    """(어두운 색, 밝은 색, 밝은 색의 비율 0~1)"""
    light, a, b = oklab(colour)
    chroma = (a * a + b * b) ** 0.5
    if a < -0.006 and chroma < 0.06:
        b -= COOL
    grey = max(0.0, 1 - chroma / 0.06)
    penalty = dict.fromkeys(MIX, 0.0)
    if not (a < -0.022 and chroma > 0.04):  # 원래 초록인 점은 벌점이 없다
        penalty |= dict.fromkeys("Ggl", GREEN * grey)
    penalty["H"] = OLIVE * grey
    best = None
    for i, j in combinations_with_replacement(MIX, 2):
        p, q = LAB[i], LAB[j]
        dl, da, db = q[0] - p[0], q[1] - p[1], q[2] - p[2]
        span = dl * dl + HUE * (da * da + db * db)
        t = ((light - p[0]) * dl + HUE * ((a - p[1]) * da + (b - p[2]) * db)) / span if span else 0.0
        t = round(min(1.0, max(0.0, t)) * 16) / 16
        cost = ((light - p[0] - t * dl) ** 2 + HUE * ((a - p[1] - t * da) ** 2 + (b - p[2] - t * db) ** 2)
                + SPREAD * span * t * (1 - t) + penalty[i] * (1 - t) + penalty[j] * t)
        if best is None or cost < best[0]:
            best = (cost, i, j, t) if dl >= 0 else (cost, j, i, 1 - t)
    return best[1:]


def convert(src: Path, crop: tuple[int, int, int, int], touch: Path | None) -> Image.Image:
    """src의 crop 범위를 416×224의 16색 그림으로. touch는 src와 같은 크기의 손질층(16색, 투명은 그대로 둠)"""
    im = Image.open(src).convert("RGB")
    small = im.crop(crop).resize(SIZE, Image.Resampling.LANCZOS)
    out = Image.new("RGBA", SIZE)
    px, put, plans = small.load(), out.load(), {}
    for y in range(SIZE[1]):
        for x in range(SIZE[0]):
            key = tuple(v & 0xFC | 2 for v in px[x, y])  # 채널당 6비트로 묶어 계산을 다시 쓴다
            if key not in plans:
                plans[key] = plan(key)
            dark, bright, t = plans[key]
            put[x, y] = MIX[bright if t * 16 > BAYER[y % 4][x % 4] + 0.5 else dark] + (255,)
    if touch:
        layer = Image.open(touch).convert("RGBA")
        assert layer.size == im.size, (touch, layer.size, im.size)
        layer = layer.crop(crop).resize(SIZE, Image.Resampling.NEAREST)
        out.paste(layer, (0, 0), layer)
    return out
