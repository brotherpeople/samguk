# 도시 이동 지도: 한반도 전체 576×768(경도 124.0→x 0, 1도에 80px / 위도 42.6→y 0, 1도에 90px. game/data/world.json과 같은 틀).
# 해안선, 강, 산줄기는 경위도를 대략 손으로 적었고(모두 [대략]), 옛 전략 지도처럼 가로, 세로, 45도 선분으로만 꺾는다.
# 바다는 파랑, 평지는 초록, 산은 갈색 계열. dark=True면 같은 그림을 0.7 밝기로 만든다(적 영토에 겹쳐 그릴 그림).
import math
import random

from PIL import Image, ImageDraw

from kit import rim
from palette import MIX, scaled
from terrain import dith

W, H = 576, 768


def ll(lon, lat):
    return ((lon - 124.0) * 80, (42.6 - lat) * 90)


# 육지 둘레: 왼쪽 위 → 위 → 동해안 → 남해안 → 서해안 → 압록강 하구 → 요동 해안. 압록강 북쪽은 틀 끝까지 땅이다.
# EAST_END, WEST_END는 고구려 경계선이 해안과 만나는 점이다(COAST 안에 그대로 들어 있다)
EAST_END, WEST_END = (128.3, 38.65), (124.85, 38.2)
COAST = [(124.0, 42.6), (130.95, 42.6), (130.7, 42.3), (130.3, 42.05), (129.8, 41.8), (129.7, 41.4), (129.4, 41.0), (129.2, 40.7),
         (128.6, 40.35), (128.0, 40.05), (127.6, 39.85), (127.4, 39.55), (127.5, 39.15), (127.9, 38.95), EAST_END, (128.6, 38.2),
         (128.95, 37.75), (129.2, 37.4), (129.4, 36.9), (129.45, 36.4), (129.45, 36.05), (129.4, 35.5), (129.1, 35.15), (128.9, 35.05),
         (128.6, 35.0), (128.4, 34.85), (128.1, 34.9), (127.7, 34.7), (127.4, 34.55), (127.2, 34.45), (126.9, 34.4), (126.55, 34.3),
         (126.35, 34.55), (126.35, 34.8), (126.45, 35.1), (126.38, 35.4), (126.55, 35.75), (126.7, 36.0), (126.5, 36.3), (126.45, 36.55),
         (126.15, 36.75), (126.35, 36.95), (126.8, 36.9), (126.95, 36.97), (126.75, 37.25), (126.62, 37.45), (126.6, 37.65),
         (126.66, 37.76), (126.45, 37.85), (126.2, 37.88), (125.9, 37.95), (125.6, 37.9), (125.3, 37.85), (125.05, 37.95), (124.75, 38.1),
         WEST_END, (125.1, 38.55), (125.2, 38.72), (125.35, 39.0), (125.4, 39.3), (125.15, 39.5), (124.75, 39.6), (124.4, 39.85),
         (124.0, 39.75)]
ISLANDS = [[(126.36, 37.77), (126.52, 37.76), (126.54, 37.64), (126.45, 37.6), (126.37, 37.65)],  # 강화
           [(126.15, 34.5), (126.35, 34.48), (126.3, 34.38), (126.15, 34.38)],  # 진도
           [(127.85, 34.85), (128.0, 34.85), (128.0, 34.72), (127.85, 34.72)],  # 남해
           [(128.55, 34.95), (128.72, 34.95), (128.72, 34.75), (128.55, 34.75)]]  # 거제
# 고구려와 백제의 경계: 예성강 상류에서 황해도를 가로질러 동해안까지(369년 가을, [대략, 학설이 갈림])
BORDER = [EAST_END, (127.6, 38.4), (126.6, 38.24), (126.0, 38.2), WEST_END]
RIVERS = [  # (폭, 경위도 점들). 하구가 앞이다
    (3, [(124.4, 39.85), (124.9, 40.35), (125.4, 40.55), (125.9, 40.9), (126.2, 41.03), (126.9, 41.55), (127.5, 41.45), (128.05, 41.75)]),  # 압록강
    (3, [(125.2, 38.72), (125.5, 38.75), (125.75, 38.98), (126.0, 39.25), (126.35, 39.6), (126.7, 39.95)]),  # 대동강
    (2, [(126.45, 37.85), (126.42, 38.1), (126.6, 38.45), (126.75, 38.8)]),  # 예성강
    (3, [(126.66, 37.76), (126.82, 37.9), (127.0, 38.0), (127.15, 38.15), (127.25, 38.5), (127.3, 38.9)]),  # 임진강
    (4, [(126.66, 37.76), (126.8, 37.66), (126.95, 37.58), (127.1, 37.58), (127.31, 37.55)]),  # 한강
    (3, [(127.31, 37.55), (127.45, 37.7), (127.65, 37.85), (127.8, 38.0), (127.85, 38.35)]),  # 북한강
    (3, [(127.31, 37.55), (127.5, 37.45), (127.7, 37.2), (127.9, 36.98), (128.15, 36.95), (128.45, 37.15)]),  # 남한강
    (3, [(126.7, 36.0), (126.95, 36.15), (127.1, 36.45), (127.4, 36.5), (127.6, 36.2), (127.55, 35.75)]),  # 금강
    (2, [(126.35, 34.78), (126.6, 34.95), (126.75, 35.05), (126.9, 35.2), (126.95, 35.35)]),  # 영산강
    (3, [(128.95, 35.1), (128.75, 35.35), (128.45, 35.55), (128.4, 35.95), (128.3, 36.3), (128.6, 36.55), (128.9, 36.8), (129.0, 37.1)]),  # 낙동강
]
RANGES = [  # 큰 산줄기: (봉우리 크기, 경위도 점들)
    (1.3, [(128.05, 41.95), (127.9, 41.3), (127.5, 40.7), (127.6, 40.2), (127.9, 39.5), (128.1, 38.75), (128.45, 38.1), (128.6, 37.75),
           (128.9, 37.15), (128.45, 36.95), (127.9, 36.55), (127.75, 35.85), (127.7, 35.35)]),  # 백두대간
    (1.1, [(126.9, 41.1), (126.95, 40.4), (127.15, 39.7)]),  # 낭림
    (1.0, [(125.9, 38.45), (126.4, 38.6), (126.95, 38.8)]),  # 멸악
    (1.0, [(124.6, 41.9), (125.4, 41.6), (126.0, 41.9), (127.0, 42.3)]),  # 압록강 북쪽 산간
    (.9, [(128.6, 36.2), (128.95, 35.7)]),  # 영남 동쪽
]
HIGHLANDS = [(127.6, 40.2, 129.3, 41.7, 70, 1.0), (128.0, 37.0, 129.1, 38.6, 40, .9), (124.2, 40.9, 127.5, 42.5, 50, .9)]  # 고원과 산간: (경위도 상자, 수, 크기)


def octi(pts):
    """선분을 가로, 세로, 45도로만 꺾는다: 두 점 사이를 사선으로 먼저 가고 나머지를 곧게 간다. 겹친 점은 뺀다"""
    q = [(round(x), round(y)) for x, y in pts]; out = [q[0]]
    for (ax, ay), (bx, by) in zip(q, q[1:]):
        dx, dy = bx - ax, by - ay; k = min(abs(dx), abs(dy))
        sx, sy = (dx > 0) - (dx < 0), (dy > 0) - (dy < 0)
        for p in ((ax + sx * k, ay + sy * k), (bx, by)):
            if p != out[-1]: out.append(p)
    return out


def px(pts): return octi([ll(*p) for p in pts])


def goguryeo_polygon():
    """고구려 영토: 경계선 북쪽의 땅만(바다를 덮지 않는다). world.json의 territories에 이 점들을 적는다"""
    e, w = COAST.index(EAST_END), COAST.index(WEST_END)
    ring = px(COAST[:e + 1]) + px(BORDER)[1:] + px(COAST[w:])[1:]
    return [list(p) for i, p in enumerate(ring) if p != ring[i - 1]]


def land_mask():
    land = Image.new("1", (W, H)); d = ImageDraw.Draw(land)
    d.polygon(px(COAST + COAST[:1]), fill=1)
    for isl in ISLANDS: d.polygon(px(isl + isl[:1]), fill=1)
    return land


def peaks():
    """산줄기를 따라 봉우리를 놓고, 둘레에 작은 뫼를 흩는다. 강과 바다는 비킨다. 앞뒤 순서는 y로 정한다"""
    land = land_mask(); out = []; rnd = random.Random(11)
    for size, pts in RANGES:
        q = [ll(*p) for p in pts]
        for (ax, ay), (bx, by) in zip(q, q[1:]):
            n = max(1, int(math.hypot(bx - ax, by - ay) / 5))
            for i in range(n):
                t = i / n; x, y = ax + (bx - ax) * t, ay + (by - ay) * t
                out.append((x, y, size * 1.25))  # 산줄기 등뼈의 큰 봉우리
                for _ in range(2):
                    out.append((x + rnd.uniform(-13, 13), y + rnd.uniform(-9, 9), size * rnd.uniform(.7, 1.05)))
    for lon0, lat0, lon1, lat1, count, size in HIGHLANDS:
        for _ in range(count):
            out.append((*ll(rnd.uniform(lon0, lon1), rnd.uniform(lat0, lat1)), size * rnd.uniform(.7, 1.1)))
    out = [(x, y, s) for x, y, s in out if 0 <= x < W and 0 <= y < H and land.getpixel((int(x), int(y))) and not near_river(x, y, 5)]
    return sorted(out, key=lambda p: p[1])


def near_river(x, y, r):
    for _, pts in RIVERS:
        q = [ll(*p) for p in pts]
        for (ax, ay), (bx, by) in zip(q, q[1:]):
            dx, dy = bx - ax, by - ay; t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
            if math.hypot(x - ax - t * dx, y - ay - t * dy) < r: return True
    return False


def world(dark):
    land = land_mask(); L = land.load()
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
    for w, pts in RIVERS:  # 강: 짙은 테 안에 물빛, 가운데 밝은 줄
        q = px(pts)
        d.line(q, fill=MIX["N"] + (255,), width=w + 2, joint="curve")
        d.line(q, fill=MIX["n"] + (255,), width=w, joint="curve")
        if w >= 3: d.line(q, fill=MIX["c"] + (255,), width=1)
    for gx, gy, s in peaks():  # 산: 왼쪽은 밝고 오른쪽은 그늘진 뫼
        cx, cy = gx, gy; hw, ht = 5 * s, 6 * s
        for yy in range(int(cy - ht) - 1, int(cy) + 1):
            for xx in range(int(cx - hw) - 1, int(cx + hw) + 2):
                if not (0 <= xx < W and 0 <= yy < H): continue
                q = abs(xx - cx) / hw
                top = cy - ht * (1 - q ** 1.6) if q < 1 else None
                if top is None or yy < top: continue
                c = "B" if yy < top + 1 else ("s" if dith(xx, yy, .7) else "b") if xx < cx - 1 else "b" if xx < cx + 1 else "B" if dith(xx, yy, .6) else "b"
                if yy >= cy - 1: c = "G"
                p[xx, yy] = MIX[c] + (255,)
        if 0 <= int(cx) < W and 0 <= int(cy - ht) < H: p[int(cx), int(cy - ht)] = MIX["w" if s > 1.3 else "s"] + (255,)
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
