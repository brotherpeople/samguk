# 도시 이동 지도. 좌표는 한반도 전체 576×768 틀(경도 124.0→x 0, 1도에 80px / 위도 42.6→y 0, 1도에 90px)로 적고,
# 지금은 한성 둘레 조각(FRAME)만 그린다. 해안선, 강, 산은 경위도를 대략 손으로 적었다(모두 [대략]).
# 바다는 파랑, 평지는 초록, 산은 갈색 계열. dark=True면 같은 그림을 0.7 밝기로 만든다(적 영토에 겹쳐 그릴 그림).
import math

from PIL import Image, ImageDraw

from palette import MIX, scaled
from terrain import dith

FRAME = (160, 400, 352, 544)  # 576×768 틀 안의 조각: 경도 126.0~128.4, 위도 38.16~36.56


def ll(lon, lat):
    return ((lon - 124.0) * 80, (42.6 - lat) * 90)


# 육지: 황해도 남쪽 해안 → 한강 하구 → 경기 해안 → 아산만 → 태안. 동쪽은 조각 끝까지 땅
COAST = [(126.0, 38.3), (126.0, 37.95), (126.2, 37.88), (126.4, 37.82), (126.55, 37.79), (126.66, 37.76),
         (126.6, 37.7), (126.55, 37.62), (126.62, 37.5), (126.66, 37.4), (126.73, 37.3), (126.68, 37.2),
         (126.82, 37.05), (126.95, 36.97), (126.8, 36.91), (126.6, 36.98), (126.45, 36.95), (126.3, 36.9),
         (126.15, 36.78), (126.25, 36.62), (126.3, 36.4), (128.6, 36.4), (128.6, 38.3)]
ISLANDS = [[(126.36, 37.77), (126.52, 37.76), (126.54, 37.64), (126.45, 37.6), (126.37, 37.65)],  # 강화
           [(126.42, 37.5), (126.5, 37.5), (126.5, 37.45), (126.42, 37.44)]]
RIVERS = [  # (폭, 경위도 점들)
    (4, [(126.66, 37.76), (126.8, 37.62), (126.9, 37.57), (127.0, 37.52), (127.1, 37.53), (127.2, 37.55), (127.31, 37.53)]),  # 한강
    (3, [(127.31, 37.53), (127.4, 37.62), (127.5, 37.75), (127.62, 37.84), (127.73, 37.88), (127.8, 38.0), (127.82, 38.3)]),  # 북한강
    (3, [(127.31, 37.53), (127.48, 37.48), (127.63, 37.3), (127.8, 37.1), (127.92, 36.98), (128.1, 36.92), (128.37, 36.98), (128.6, 37.0)]),  # 남한강
    (3, [(126.66, 37.76), (126.8, 37.88), (127.0, 38.0), (127.1, 38.1), (127.15, 38.3)]),  # 임진강
    (2, [(126.45, 37.81), (126.45, 37.95), (126.5, 38.3)]),  # 예성강 하류
]
PEAKS = [(126.98, 37.66, 1.2), (127.18, 37.48, 1), (126.96, 37.44, .9), (128.05, 37.37, 1.3), (127.3, 36.82, 1),
         (127.05, 36.78, .9), (127.5, 36.75, .9), (127.25, 37.9, 1), (127.4, 38.05, 1.1)]


def peaks():
    """산: 이름난 봉우리와 동쪽 산간(강원) 고지에 흩어 놓는다. 앞뒤 순서는 y로 정한다"""
    out = [(*ll(a, b), s) for a, b, s in PEAKS]
    for i in range(70):  # 동쪽 산간: 경도 127.6 동쪽, 강을 비켜서
        lon = 127.55 + (i * 0.6180339 % 1) * 1.05; lat = 36.6 + (i * 0.4142136 % 1) * 1.6
        x, y = ll(lon, lat)
        if lon > 127.6 + .25 * math.sin(lat * 5) and not near_river(x, y, 6):
            out.append((x, y, .8 + .5 * ((i * 7) % 5) / 4))
    return sorted(out, key=lambda p: p[1])


def near_river(x, y, r):
    for _, pts in RIVERS:
        q = [ll(*p) for p in pts]
        for (ax, ay), (bx, by) in zip(q, q[1:]):
            dx, dy = bx - ax, by - ay; t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
            if math.hypot(x - ax - t * dx, y - ay - t * dy) < r: return True
    return False


def octi(pts):
    """옛 전략 지도처럼 선분을 가로, 세로, 45도로만 꺾는다: 두 점 사이를 사선으로 먼저 가고 나머지를 곧게 간다"""
    q = [(round(x), round(y)) for x, y in pts]; out = [q[0]]
    for (ax, ay), (bx, by) in zip(q, q[1:]):
        dx, dy = bx - ax, by - ay; k = min(abs(dx), abs(dy))
        sx, sy = (dx > 0) - (dx < 0), (dy > 0) - (dy < 0)
        out += [(ax + sx * k, ay + sy * k), (bx, by)]
    return out


def world(dark):
    x0, y0, x1, y1 = FRAME; W, H = x1 - x0, y1 - y0
    at = lambda lon, lat: (ll(lon, lat)[0] - x0, ll(lon, lat)[1] - y0)
    land = Image.new("1", (W, H)); d = ImageDraw.Draw(land)
    d.polygon(octi([at(*p) for p in COAST + COAST[:1]]), fill=1)
    for isl in ISLANDS: d.polygon(octi([at(*p) for p in isl + isl[:1]]), fill=1)
    L = land.load(); on = lambda x, y: L[min(W - 1, max(0, x)), min(H - 1, max(0, y))]  # 조각 밖은 가장자리와 같다고 본다
    im = Image.new("RGBA", (W, H)); px = im.load()
    for y in range(H):
        for x in range(W):
            n = .5 + .3 * math.sin((x + x0) / 13 + 2 * math.sin((y + y0) / 17)) + .2 * math.sin((y + y0) / 7.3)
            if on(x, y):
                shore = not (on(x - 1, y) and on(x + 1, y) and on(x, y - 1) and on(x, y + 1))
                c = "s" if shore else "l" if dith(x + x0, y + y0, n * .5) else "g"
            else:
                coast = on(x - 1, y) or on(x + 1, y) or on(x, y - 1) or on(x, y + 1)
                wave = (y + y0) % 6 == 0 and ((x + x0) // 3 + (y + y0) // 6) % 4 == 0
                c = "c" if coast or wave else "N" if dith(x + x0, y + y0, .2 * n) else "n"
            px[x, y] = MIX[c] + (255,)
    # 강: 짙은 테 안에 물빛, 가운데 밝은 줄
    d = ImageDraw.Draw(im)
    for w, pts in RIVERS:
        q = octi([at(*p) for p in pts])
        d.line(q, fill=MIX["N"] + (255,), width=w + 2, joint="curve")
        d.line(q, fill=MIX["n"] + (255,), width=w, joint="curve")
        if w >= 3: d.line(q, fill=MIX["c"] + (255,), width=1)
    # 산: 봉우리 하나마다 왼쪽은 밝고 오른쪽은 그늘진 둥근 뫼
    for gx, gy, s in peaks():
        cx, cy = gx - x0, gy - y0; hw, ht = 5 * s, 6 * s
        for yy in range(int(cy - ht) - 1, int(cy) + 1):
            for xx in range(int(cx - hw) - 1, int(cx + hw) + 2):
                if not (0 <= xx < W and 0 <= yy < H): continue
                q = abs(xx - cx) / hw
                top = cy - ht * (1 - q ** 1.6) if q < 1 else None
                if top is None or yy < top: continue
                e = yy < top + 1
                c = "B" if e else ("s" if dith(xx, yy, .7) else "b") if xx < cx - 1 else "b" if xx < cx + 1 else "B" if dith(xx, yy, .6) else "b"
                if yy >= cy - 1: c = "G"
                px[xx, yy] = MIX[c] + (255,)
        if 0 <= int(cx) < W and 0 <= int(cy - ht) < H: px[int(cx), int(cy - ht)] = MIX["w" if s > 1 else "s"] + (255,)
    if dark:
        table = {c + (255,): scaled(c) + (255,) for c in MIX.values()}
        im.putdata([table[p] for p in im.get_flattened_data()])
    return im
