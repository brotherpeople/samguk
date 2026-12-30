# 도시 이동 지도: 구역별 두 장(han: 한강 일대, southeast: 경주와 울산). 도시, 영토 다각형, 이름 자리는 game/data/world/<id>.json에 있다.
# 그림 좌표: x = (경도 - lon0) × 너비 / (lon1 - lon0), y = (lat1 - 위도) × 높이 / (lat1 - lat0). bounds = [lon0, lat0, lon1, lat1].
# 해안선, 강, 산줄기, 국경은 경위도를 대략 손으로 적었고(모두 [대략]), 옛 전략 지도처럼 가로, 세로, 45도 선분으로만 꺾는다.
# 바다는 파랑, 평지는 초록, 산은 갈색 계열. dark=True면 같은 그림을 0.7 밝기로 만든다(적 영토에 겹쳐 그릴 그림).
import json
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

from kit import rim
from palette import MIX, scaled
from terrain import dith

ROOT = Path(__file__).resolve().parents[2]
FONT = ROOT / "game" / "assets" / "fonts" / "HBIOS-SYS.ttf"
W, H = 576, 512
NATIONS = {"baekje": ("백제", "n"), "goguryeo": ("고구려", "r"), "silla": ("신라", "y"), "gaya": ("가야", "c")}  # 이름, 점 색


def _han():
    # 서해안: 남쪽(틀 밖)에서 옹진반도 끝(틀 밖)까지
    west = [(126.4, 36.0), (126.7, 36.0), (126.52, 36.15), (126.58, 36.25), (126.52, 36.4), (126.5, 36.55), (126.4, 36.62),
            (126.3, 36.6), (126.14, 36.7), (126.16, 36.85), (126.22, 36.93), (126.35, 36.95), (126.42, 36.88), (126.5, 37.02),
            (126.7, 36.96), (126.85, 36.93), (126.98, 36.96), (126.95, 37.02), (126.82, 37.08), (126.68, 37.18), (126.8, 37.28),
            (126.68, 37.34), (126.62, 37.46), (126.68, 37.56), (126.58, 37.72), (126.66, 37.77), (126.56, 37.83), (126.45, 37.85),
            (126.35, 37.8), (126.2, 37.83), (126.1, 37.92), (126.0, 37.88), (125.95, 37.98), (125.82, 38.0), (125.72, 38.02),
            (125.68, 37.92), (125.72, 37.78), (125.6, 37.72), (125.45, 37.72), (125.38, 37.9), (125.22, 37.9), (125.1, 37.98),
            (124.95, 37.96)]
    # 육지 둘레: 서해안 → 틀 밖 왼쪽 위 → 동해안(오른쪽 위 구석) → 틀 밖 오른쪽과 아래
    east = [(127.9, 38.95), (128.12, 38.78), (128.3, 38.65), (128.38, 38.55), (128.5, 38.4), (128.65, 38.2)]
    coast = west + [(124.9, 38.2), (124.9, 39.2)] + east + [(128.9, 38.2), (128.9, 36.0)]
    north = [(128.3, 38.65), (127.95, 38.45), (127.5, 38.4), (127.1, 38.25), (126.6, 38.24), (126.0, 38.2), (124.9, 38.2)]  # 고구려 ↔ 백제
    side = [(127.95, 38.45), (128.2, 38.0), (128.15, 37.55), (128.3, 37.1), (127.95, 36.75), (127.9, 36.0)]  # 백제의 동쪽 끝
    return dict(
        bounds=[125.6, 36.2, 128.4, 38.7], coast=coast,
        islands=[[(126.36, 37.8), (126.5, 37.77), (126.52, 37.62), (126.44, 37.6), (126.36, 37.66)],  # 강화
                 [(126.2, 37.82), (126.31, 37.82), (126.31, 37.74), (126.22, 37.74)],  # 교동
                 [(126.42, 37.53), (126.54, 37.52), (126.52, 37.44), (126.42, 37.44)],  # 영종
                 [(126.31, 36.6), (126.38, 36.6), (126.43, 36.42), (126.36, 36.4)],  # 안면
                 [(126.08, 37.26), (126.15, 37.26), (126.15, 37.2), (126.08, 37.2)]],  # 덕적
        island_owner="baekje",
        rivers=[  # (폭, 경위도 점들). 하구가 앞이다
            (4, [(126.45, 37.85), (126.42, 38.02), (126.5, 38.2), (126.62, 38.34), (126.68, 38.55), (126.78, 38.75)]),  # 예성강
            (5, [(126.62, 37.76), (126.74, 37.86), (126.85, 37.97), (127.0, 38.02), (127.12, 38.12), (127.18, 38.3), (127.3, 38.45), (127.32, 38.75)]),  # 임진강
            (7, [(126.6, 37.77), (126.74, 37.66), (126.88, 37.57), (127.0, 37.58), (127.14, 37.6), (127.31, 37.54)]),  # 한강
            (5, [(127.31, 37.54), (127.42, 37.68), (127.55, 37.8), (127.72, 37.88), (127.75, 38.05), (127.95, 38.2), (128.0, 38.35)]),  # 북한강
            (5, [(127.31, 37.54), (127.5, 37.42), (127.65, 37.28), (127.75, 37.08), (127.92, 36.97), (128.15, 36.98), (128.35, 37.1), (128.45, 37.3)]),  # 남한강
            (5, [(126.7, 36.0), (126.9, 36.12), (126.92, 36.3), (127.1, 36.46), (127.35, 36.48), (127.5, 36.38), (127.6, 36.2), (127.62, 36.0)]),  # 금강
            (3, [(126.95, 36.96), (127.05, 36.9), (127.2, 36.97), (127.35, 37.0)]),  # 안성천
        ],
        ranges=[  # 산줄기: (봉우리 크기, 경위도 점들)
            (1.3, [(128.1, 38.75), (128.35, 38.4), (128.45, 38.0), (128.55, 37.65)]),  # 태백
            (1.2, [(128.45, 37.15), (128.15, 36.88), (127.92, 36.6), (127.88, 36.3), (127.75, 36.05)]),  # 소백
            (.9, [(128.0, 37.4), (127.6, 37.05), (127.15, 36.8), (126.8, 36.65), (126.62, 36.45)]),  # 차령
            (1.0, [(128.4, 37.75), (127.9, 37.65), (127.6, 37.55)]),  # 광주 동쪽
            (1.0, [(125.85, 38.4), (126.25, 38.55), (126.45, 38.7)]),  # 멸악
            (1.1, [(126.95, 38.7), (127.25, 38.55), (127.6, 38.6)]),  # 마식령
        ],
        highlands=[(127.4, 37.8, 128.4, 38.6, 34, .9), (127.7, 37.1, 128.4, 37.7, 22, .9), (126.9, 38.3, 128.0, 38.7, 14, .8),
                   (126.7, 36.2, 127.8, 37.3, 14, .6)],  # 고원과 구릉: (경위도 상자, 수, 크기)
        territories={"goguryeo": [[(124.9, 39.2)] + east[:2], north],
                     "baekje": [("rev", north[1:]), side, west + [(124.9, 37.96)]]},
        borders=[north, side])


def _southeast():
    # 남해안(서→동)과 동해안(남→북)
    south = [(127.7, 34.9), (127.95, 34.93), (128.05, 35.03), (128.15, 34.96), (128.32, 34.95), (128.45, 35.04), (128.52, 35.1),
             (128.57, 35.21), (128.64, 35.12), (128.72, 35.08), (128.84, 35.1), (128.97, 35.06)]
    silla_coast = [(129.25, 35.25), (129.34, 35.36), (129.37, 35.46), (129.44, 35.49), (129.46, 35.65), (129.5, 35.8), (129.5, 35.94),
                   (129.57, 36.08), (129.45, 36.05), (129.37, 36.0), (129.36, 36.08), (129.4, 36.17), (129.43, 36.25)]
    coast = south + [(129.05, 35.08), (129.13, 35.15), (129.21, 35.17)] + silla_coast + [(129.45, 36.6), (127.7, 36.6)]
    shared = [(128.65, 35.6), (128.9, 35.48), (129.05, 35.3), (129.13, 35.15)]  # 신라 ↔ 가야
    silla = [(129.43, 36.25), (129.15, 36.27), (128.85, 36.15), (128.6, 36.12), (128.55, 35.9)] + shared
    gaya = [(128.65, 35.6), (128.45, 35.62), (128.32, 35.88), (128.08, 36.0), (127.8, 36.0)]
    return dict(
        bounds=[128.0, 35.0, 129.6, 36.4], coast=coast,
        islands=[[(128.6, 34.98), (128.68, 35.05), (128.74, 35.0), (128.74, 34.85), (128.6, 34.85)],  # 거제
                 [(128.79, 35.05), (128.85, 35.05), (128.84, 35.01), (128.8, 35.01)]],  # 가덕
        island_owner="gaya",  # 거제 소속은 [학설이 갈림]
        rivers=[
            (6, [(128.95, 35.06), (128.97, 35.22), (128.88, 35.38), (128.7, 35.37), (128.52, 35.4), (128.38, 35.55), (128.37, 35.75), (128.42, 35.92), (128.34, 36.12), (128.28, 36.3), (128.25, 36.5)]),  # 낙동강
            (4, [(128.52, 35.4), (128.3, 35.33), (128.16, 35.2), (127.9, 35.16)]),  # 남강
            (3, [(128.88, 35.38), (128.76, 35.5), (128.8, 35.62), (128.95, 35.7)]),  # 밀양강
            (3, [(128.42, 35.92), (128.6, 35.88), (128.82, 35.93), (129.0, 36.05), (129.05, 36.2)]),  # 금호강
            (3, [(129.37, 36.0), (129.3, 35.98), (129.18, 35.89), (129.155, 35.83), (129.155, 35.76), (129.14, 35.68)]),  # 형산강
            (3, [(129.37, 35.47), (129.27, 35.55), (129.12, 35.57), (129.03, 35.55)]),  # 태화강
        ],
        ranges=[
            (1.2, [(129.25, 36.45), (129.1, 36.22), (129.08, 36.05)]),  # 보현
            (1.3, [(129.0, 35.68), (128.98, 35.52), (128.92, 35.42)]),  # 영남알프스
            (.8, [(129.34, 35.82), (129.36, 35.68), (129.28, 35.58)]),  # 토함
            (1.1, [(128.55, 36.03), (128.75, 36.0)]),  # 팔공
            (1.0, [(128.55, 35.78), (128.55, 35.64)]),  # 비슬
            (1.3, [(128.08, 36.42), (128.1, 36.12), (128.08, 35.82), (128.02, 35.55), (128.0, 35.3)]),  # 가야산
        ],
        highlands=[(128.6, 36.15, 129.3, 36.4, 14, .8), (128.0, 35.5, 128.3, 36.3, 14, .9), (128.1, 35.2, 128.45, 35.3, 6, .6)],
        territories={"silla": [silla, [(129.21, 35.17)] + silla_coast],
                     "gaya": [gaya, [(127.7, 36.0), (127.7, 34.9)] + south[1:] + [(129.05, 35.08), (129.13, 35.15)], ("rev", shared)]},
        borders=[silla, gaya])


MAPS = {"han": _han(), "southeast": _southeast()}


def data(name):
    return json.loads((ROOT / "game" / "data" / "world" / f"{name}.json").read_text(encoding="utf-8"))


def project(name, lon, lat):
    lon0, lat0, lon1, lat1 = MAPS[name]["bounds"]
    return ((lon - lon0) * W / (lon1 - lon0), (lat1 - lat) * H / (lat1 - lat0))


def octi(pts):
    """선분을 가로, 세로, 45도로만 꺾는다: 두 점 사이를 사선으로 먼저 가고 나머지를 곧게 간다. 겹친 점은 뺀다"""
    q = [(round(x), round(y)) for x, y in pts]; out = [q[0]]
    for (ax, ay), (bx, by) in zip(q, q[1:]):
        dx, dy = bx - ax, by - ay; k = min(abs(dx), abs(dy))
        sx, sy = (dx > 0) - (dx < 0), (dy > 0) - (dy < 0)
        for p in ((ax + sx * k, ay + sy * k), (bx, by)):
            if p != out[-1]: out.append(p)
    return out


def px(name, pts): return octi([project(name, *p) for p in pts])


def clip(poly):
    """다각형을 그림 틀 [0, W]×[0, H]로 자른다(Sutherland-Hodgman)"""
    for axis, bound, keep_less in ((0, 0, False), (0, W, True), (1, 0, False), (1, H, True)):
        inside = lambda p: p[axis] <= bound if keep_less else p[axis] >= bound
        out = []
        for a, b in zip(poly[-1:] + poly[:-1], poly):
            if inside(a) != inside(b):
                t = (bound - a[axis]) / (b[axis] - a[axis])
                out.append(tuple(round(a[i] + t * (b[i] - a[i])) for i in (0, 1)))
            if inside(b): out.append(b)
        poly = [p for i, p in enumerate(out) if p != out[i - 1]]
    return poly


def territory(name, nation):
    """영토 다각형(그림 픽셀). game/data/world/<id>.json의 territories에 이 점들을 적는다.
    MAPS의 영토는 토막의 목록이다. 국경은 그은 방향대로 한 번만 꺾고, 반대로 도는 쪽은 ("rev", 토막)으로 그 점들을 뒤집어 쓴다.
    그래서 국경선과 두 영토가 같은 길을 쓴다"""
    ring = []
    for part in MAPS[name]["territories"][nation]:
        ring += px(name, part[1])[::-1] if part[0] == "rev" else px(name, part)
    return [list(p) for p in clip(octi(ring + ring[:1]))]


def land_mask(name):
    m = MAPS[name]
    land = Image.new("1", (W, H)); d = ImageDraw.Draw(land)
    for ring in [m["coast"]] + m["islands"]:
        d.polygon(px(name, ring + ring[:1]), fill=1)
    return land


def near_line(q, x, y, r):
    for (ax, ay), (bx, by) in zip(q, q[1:]):
        dx, dy = bx - ax, by - ay; t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
        if math.hypot(x - ax - t * dx, y - ay - t * dy) < r: return True
    return False


def peaks(name, land, keep_clear):
    """산줄기를 따라 봉우리를 놓고, 둘레에 작은 뫼를 흩는다. 강, 바다, 도시 자리는 비킨다. 앞뒤 순서는 y로 정한다"""
    m = MAPS[name]; out = []; rnd = random.Random(11)
    for size, pts in m["ranges"]:
        q = [project(name, *p) for p in pts]
        for (ax, ay), (bx, by) in zip(q, q[1:]):
            n = max(1, int(math.hypot(bx - ax, by - ay) / 9))
            for i in range(n):
                t = i / n; x, y = ax + (bx - ax) * t, ay + (by - ay) * t
                out.append((x, y, size * 1.7))  # 산줄기 등뼈의 큰 봉우리
                for _ in range(2):
                    out.append((x + rnd.uniform(-24, 24), y + rnd.uniform(-16, 16), size * rnd.uniform(1.0, 1.4)))
    for lon0, lat0, lon1, lat1, count, size in m["highlands"]:
        for _ in range(count):
            out.append((*project(name, rnd.uniform(lon0, lon1), rnd.uniform(lat0, lat1)), size * rnd.uniform(1.0, 1.4)))
    rivers = [px(name, pts) for _, pts in m["rivers"]]
    out = [(x, y, s) for x, y, s in out if 0 <= x < W and 0 <= y < H and land.getpixel((int(x), int(y)))
           and not any(near_line(q, x, y, 9) for q in rivers) and all(math.hypot(x - cx, y - cy) > 22 for cx, cy in keep_clear)]
    return sorted(out, key=lambda p: p[1])


def dashes(p, land, q):
    """굵은 점선: 2px 굵기, 4px 켜짐, 4px 꺼짐. 바다에는 긋지 않는다"""
    i = 0
    for (ax, ay), (bx, by) in zip(q, q[1:]):
        n = max(abs(bx - ax), abs(by - ay))
        for k in range(n):
            x, y = ax + (bx - ax) * k // n, ay + (by - ay) * k // n
            if i % 8 < 4:
                for xx, yy in ((x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)):
                    if 0 <= xx < W and 0 <= yy < H and land.getpixel((xx, yy)): p[xx, yy] = MIX["w"] + (255,)
            i += 1


def label(im, text, at):
    """나라 이름: 16px 글자에 검은 테두리를 두르고 2배로 키운다. at은 글자의 가운데다. 안티앨리어싱을 끈다"""
    font = ImageFont.truetype(str(FONT), 16)
    small = Image.new("RGBA", (int(font.getlength(text)) + 2, 18))
    d = ImageDraw.Draw(small); d.fontmode = "1"
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            d.text((1 + a, 1 + b), text, font=font, fill=MIX["K"] + (255,))
    d.text((1, 1), text, font=font, fill=MIX["w"] + (255,))
    big = small.resize((small.width * 2, small.height * 2), Image.Resampling.NEAREST)
    im.alpha_composite(big, (at[0] - big.width // 2, at[1] - big.height // 2))


def world(name, dark=False):
    m, info = MAPS[name], data(name)
    land = land_mask(name); L = land.load()
    on = lambda x, y: L[min(W - 1, max(0, x)), min(H - 1, max(0, y))]  # 틀 밖은 가장자리와 같다고 본다
    im = Image.new("RGBA", (W, H)); p = im.load()
    for y in range(H):
        for x in range(W):
            n = .5 + .3 * math.sin(x / 13 + 2 * math.sin(y / 17)) + .2 * math.sin(y / 7.3)
            if on(x, y):
                shore = not (on(x - 1, y) and on(x + 1, y) and on(x, y - 1) and on(x, y + 1))
                c = "s" if shore else "l" if dith(x, y, n * .5) else "g"
            else:
                coast = on(x - 1, y) or on(x + 1, y) or on(x, y - 1) or on(x, y + 1)
                wave = y % 6 == 0 and (x // 3 + y // 6) % 4 == 0
                c = "c" if coast or wave else "N" if dith(x, y, .2 * n) else "n"
            p[x, y] = MIX[c] + (255,)
    d = ImageDraw.Draw(im)
    water = Image.new("1", (W, H)); wd = ImageDraw.Draw(water)
    for w, pts in m["rivers"]:  # 강: 짙은 테 안에 물빛, 가운데 밝은 줄
        q = px(name, pts)
        d.line(q, fill=MIX["N"] + (255,), width=w + 2, joint="curve")
        d.line(q, fill=MIX["n"] + (255,), width=w, joint="curve")
        if w >= 3: d.line(q, fill=MIX["c"] + (255,), width=1)
        wd.line(q, fill=1, width=w + 2, joint="curve")
    for gx, gy, s in peaks(name, land, [c["pos"] for c in info["cities"].values()]):  # 산: 왼쪽은 밝고 오른쪽은 그늘진 뫼
        hw, ht = 5 * s, 6 * s
        for yy in range(int(gy - ht) - 1, int(gy) + 1):
            for xx in range(int(gx - hw) - 1, int(gx + hw) + 2):
                if not (0 <= xx < W and 0 <= yy < H): continue
                q = abs(xx - gx) / hw
                top = gy - ht * (1 - q ** 1.6) if q < 1 else None
                if top is None or yy < top: continue
                c = "B" if yy < top + 1 else ("s" if dith(xx, yy, .7) else "b") if xx < gx - 1 else "b" if xx < gx + 1 else "B" if dith(xx, yy, .6) else "b"
                if yy >= gy - 1: c = "G"
                p[xx, yy] = MIX[c] + (255,)
        if 0 <= int(gx) < W and 0 <= int(gy - ht) < H: p[int(gx), int(gy - ht)] = MIX["w" if s > 2 else "s"] + (255,)
    # 영토: 땅에만 나라 색을 2px 간격 점으로 깔고, 국경 안쪽에 3px 띠를 두른다
    edge = Image.new("L", (W, H)); ed = ImageDraw.Draw(edge)  # 점선이 지나는 2px 자리
    for border in m["borders"]:
        q = px(name, border)
        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
            ed.line([(x + dx, y + dy) for x, y in q], fill=255)
    near = edge.filter(ImageFilter.MaxFilter(7))
    for t in info["territories"]:
        area = Image.new("1", (W, H))
        ad = ImageDraw.Draw(area)
        ad.polygon([tuple(q) for q in t["polygon"]], fill=1)
        if t["nation"] == m["island_owner"]:  # 섬은 territories에 넣지 않고 칠만 한다(이름이 두 번 찍히지 않게)
            for ring in m["islands"]:
                ad.polygon(px(name, ring + ring[:1]), fill=1)
        color = MIX[NATIONS[t["nation"]][1]] + (255,)
        for y in range(H):
            for x in range(W):
                if not area.getpixel((x, y)) or not L[x, y] or water.getpixel((x, y)): continue
                band = near.getpixel((x, y)) and not edge.getpixel((x, y))
                if band or x % 2 == 0 and y % 2 == 0: p[x, y] = color
    for border in m["borders"]:
        dashes(p, land, px(name, border))
    for t in info["territories"]:
        label(im, NATIONS[t["nation"]][0], t["label_at"])
    if dark:
        table = {c + (255,): scaled(c) + (255,) for c in MIX.values()}
        im.putdata([table[q] for q in im.get_flattened_data()])
    return im


def castle(ring=False):
    """도시의 작은 성 16×16: 다진 흙 성벽에 문루 하나. ring이면 갈 수 있는 도시: 둘레에 노란 테"""
    im = Image.new("RGBA", (16, 16)); q = im.load()
    for y in range(8, 13):  # 성벽: 사다리꼴 흙 둑
        for x in range(2 + (12 - y) // 2, 14 - (12 - y) // 2):
            q[x, y] = MIX["s" if y == 8 else "b" if x < 8 else "B"] + (255,)
    for x in (6, 7, 8, 9):  # 문: 어두운 구멍
        for y in (11, 12): q[x, y] = MIX["K"] + (255,)
    for y in range(5, 8):  # 문루: 기둥과 널지붕
        for x in range(5, 11): q[x, y] = MIX["h" if y == 7 else "b"] + (255,)
    for x in range(4, 12): q[x, 4] = MIX["K" if x in (4, 11) else "H"] + (255,)
    for x in range(5, 11): q[x, 3] = MIX["K"] + (255,)
    q[7, 2] = q[8, 2] = MIX["y"] + (255,)
    im = rim(im)
    if ring:
        out = im.copy(); o = out.load()
        for y in range(16):
            for x in range(16):
                if not im.getpixel((x, y))[3] and any(0 <= x + a < 16 and 0 <= y + b < 16 and im.getpixel((x + a, y + b))[3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    o[x, y] = MIX["y"] + (255,)
        im = out
    return im
