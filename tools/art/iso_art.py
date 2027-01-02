# 쿼터뷰 바닥 타일(32×16 마름모)과 소품. 한 칸 이웃 중심 사이는 (16, 8)px.
# 칸 (gx, gy)의 중심은 화면 ((gx - gy) * 16, (gx + gy) * 8 + 8)이다(원점은 칸 (0, 0) 마름모의 위 꼭짓점).
# 고증: 흙을 다져 쌓은 토성, 초가와 반움집이 대부분, 기와는 궁과 관청에만, 처마는 거의 곧게. 장독대와 솟대는 쓰지 않는다.
# 소품의 발자국이 여러 칸이면 칸마다 조각(part)으로도 나눈다. 칸 조각을 Iso.depth(같으면 x) 순서로 그리면 소품 전체가 되고,
# 그 사이에 선 인물도 바르게 가려진다. 긴 토성, 울타리, 목책, 장막은 처음부터 한 칸짜리 이음 조각이다.
import math
import random

from PIL import Image, ImageDraw

from kit import rim, shade
from palette import MIX
from terrain import dith

TW, TH = 32, 16


def inside(x, y):
    """마름모 안의 픽셀. 이웃 칸과 겹치지도 비지도 않게 나뉜다"""
    return abs(x + .5 - 16) / 2 + abs(y + .5 - 8) < 8


def wrap(x, y):
    """마름모 밖으로 나간 픽셀을 이웃 칸만큼 옮겨 안으로 넣는다. 그래서 같은 타일을 이어 깔면 무늬가 끊기지 않는다"""
    for a, b in ((0, 0), (16, 8), (-16, -8), (16, -8), (-16, 8), (32, 0), (-32, 0), (0, 16), (0, -16)):
        if inside(x + a, y + b): return x + a, y + b


def hsh(*v):
    return random.Random(hash(v) & 0xffffffff).random()


def cell_xy(x, y):
    """타일 픽셀 중심의 칸 공간 좌표 (X, Y). 둘 다 0..1이면 이 칸 안이다"""
    sx, sy = x + .5 - 16, y + .5
    return (sx / 16 + sy / 8) / 2, (sy / 8 - sx / 16) / 2


def tile(kind):
    if kind in ("field", "wood", "mat", "tent", "tent_inside"): return pattern_tile(kind)
    im = Image.new("RGBA", (TW, TH)); px = im.load(); rnd = random.Random(kind)

    def put(x, y, c):
        q = wrap(x, y)
        if q: px[q] = MIX[c] + (255,)

    for y in range(TH):
        for x in range(TW):
            if not inside(x, y): continue
            n = .5 + .25 * math.sin(x * .7 + y * 1.3) + .25 * math.sin(x * .31 - y * 1.9 + 2)
            if kind == "grass":  # 마을에서 걸을 수 없는 풀숲: 흙바닥보다 훨씬 어둡고 거칠다
                c = "g" if dith(x, y, n * .55) else "G"
            elif kind == "dirt":  # 흙길: 밟혀 다져진 갈색 흙
                c = "s" if dith(x, y, n * .35) else "b"
            elif kind == "yard":  # 흙마당: 쓸어 둔 밝은 흙
                c = "h" if dith(x, y, n * .2) else "s"
            px[x, y] = MIX[c] + (255,)
    if kind == "grass":  # 풀포기와 드문 들꽃
        for _ in range(9):
            x, y = rnd.randrange(32), rnd.randrange(16)
            put(x, y, "K"); put(x - 1, y - 1, "l"); put(x + 1, y - 1, "l"); put(x, y - 1, "g"); put(x, y - 2, "l")
        for _ in range(5):
            x, y = rnd.randrange(32), rnd.randrange(16); put(x, y, "l"); put(x + 1, y, "K")
        x, y = rnd.randrange(32), rnd.randrange(16); put(x, y, "w"); put(x + 1, y, "y")
    elif kind == "dirt":  # 자갈과 바퀴 자국
        for _ in range(7):
            x, y = rnd.randrange(32), rnd.randrange(16); put(x, y, "h"); put(x + 1, y, "B")
        for _ in range(6):
            x, y = rnd.randrange(32), rnd.randrange(16); put(x, y, "B")
    elif kind == "yard":  # 비질 자국
        for _ in range(6):
            x, y = rnd.randrange(32), rnd.randrange(16)
            for i in range(4): put(x + i, y + (i == 3), "b" if i % 2 == 0 else "s")
        for _ in range(4):
            x, y = rnd.randrange(32), rnd.randrange(16); put(x, y, "b")
    return im


def pattern_tile(kind):
    """칸 공간 좌표로 무늬를 그려 칸 경계(정수 X, Y)에서 이웃 타일과 이어진다"""
    im = Image.new("RGBA", (TW, TH)); px = im.load()
    for y in range(TH):
        for x in range(TW):
            if not inside(x, y): continue
            X, Y = cell_xy(x, y); X, Y = X % 1, Y % 1
            if kind == "field":  # 밭: X 방향으로 줄지어 선 푸른 작물과 짙은 고랑. 흙길의 갈색과 헷갈리지 않는다
                f = (Y * 4) % 1
                leaf = abs((X * 6 + int(Y * 4) * .5) % 1 - .5) < .32  # 포기
                if f >= .66: c = "K" if dith(x, y, .5) else "B"
                elif leaf: c = "l" if f < .36 else "g"
                else: c = "g" if f < .36 else "G"
            elif kind == "wood":  # 마루: X 방향 널. 널마다 색을 바꾸고 이음매는 엇갈린다
                k = int(Y * 4); f = (Y * 4) % 1
                c = "B" if f < .12 or ((X + k * .37) * 2) % 1 < .05 else ("b" if k % 2 else "s") if dith(x, y, .75) else "b" if k % 2 == 0 else "B"
            elif kind == "tent":  # 군막 바닥: 다진 흙에 깐 짐승 가죽. 칸마다 꿰맨 솔기와 짧은 털 결
                if X < .06 or Y < .06: c = "s" if int((X + Y) * 16) % 4 == 0 else "B"  # 솔기와 바늘땀
                else: c = "B" if hsh(int(X * 10), int(Y * 10), 7) < .07 or dith(x, y, .12) else "b"
            elif kind == "tent_inside":  # 막사 안: 다져 쓸어 둔 흙바닥에 흩어진 짚. 밝은 천막 벽, 탁자, 의자가 떠 보이게 어둡고 잔잔하다
                a, b = int(X * 8), int(Y * 8)
                r = hsh(a, b, 11)
                if r < .09 and int(((X if r < .045 else Y) * 16) % 2) == 0: c = "s"  # 짚 한 가닥
                else: c = "B" if hsh(int(X * 16), int(Y * 16), 5) < .08 else "b"
            else:  # mat: 왕골 돗자리. 1/8칸마다 결이 엇갈려 짜이고 둘레 없이 이어진다
                a, b = int(X * 8), int(Y * 8); fx, fy = (X * 8) % 1, (Y * 8) % 1
                along = (fy if (a + b) % 2 else fx)
                c = "b" if along < .18 else ("w" if along < .45 else "h") if (a + b) % 2 else ("h" if along < .5 else "s")
            px[x, y] = MIX[c] + (255,)
    return im


def edge(step):
    """걸을 수 있는 칸 위에 덧그리는 가장자리: 그 쪽 이웃이 걸을 수 없는 칸이면 짙은 흙 테와 풀이 덮인 자국"""
    im = Image.new("RGBA", (TW, TH)); px = im.load(); a, b = step
    for y in range(TH):
        for x in range(TW):
            if not inside(x, y): continue
            if not inside(x + a, y + b): px[x, y] = MIX["B"] + (255,)
            elif not inside(x + 2 * a, y + 2 * b) and (x * 3 + y) % 4 == 0: px[x, y] = MIX["G"] + (255,)
    return im


PAD = 24
CLIP = None  # (X0, X1, Y0, Y1): 칸 조각을 가를 때 이 범위 안의 면만 그린다


def clip_poly(pts, box):
    """칸 공간 다각형을 X, Y 범위로 자른다(평면 다각형이라 Z도 선형으로 따라간다)"""
    for axis, lim, keep in ((0, box[0], 1), (0, box[1], -1), (1, box[2], 1), (1, box[3], -1)):
        if not pts or lim in (math.inf, -math.inf): continue
        out = []
        for i, a in enumerate(pts):
            b = pts[(i + 1) % len(pts)]
            ia, ib = (a[axis] - lim) * keep >= 0, (b[axis] - lim) * keep >= 0
            if ia: out.append(a)
            if ia != ib:
                t = (lim - a[axis]) / (b[axis] - a[axis]); out.append(tuple(a[k] + (b[k] - a[k]) * t for k in range(3)))
        pts = out
    return pts


class Prop:
    """칸 좌표 (X, Y)와 높이 Z(px)로 면을 그린다. 칸 공간 (0, 0, 0)이 그림의 (ox, oy)다"""

    def __init__(s, w, h, ox, oy):
        w, h, ox, oy = w + 2 * PAD, h + 2 * PAD, ox + PAD, oy + PAD  # 여유를 두고 그린 뒤 prop()이 내용에 맞게 잘라 낸다
        s.im = Image.new("RGBA", (w, h)); s.px = s.im.load(); s.ox, s.oy = ox, oy; s.clip = CLIP

    def P(s, X, Y, Z=0): return (s.ox + (X - Y) * 16, s.oy + (X + Y) * 8 - Z)

    def Pi(s, X, Y, Z=0): return tuple(round(v) for v in s.P(X, Y, Z))

    def face(s, pts, tex, basis=None):
        """칸 공간 다각형을 채운다. tex(u, v, x, y)는 색 글자(None이면 비움). u, v는 basis(A, B, C)의 AB, AC 방향 좌표"""
        A, B, C = [s.P(*p) for p in (basis or pts[:3])]
        pts = [p if len(p) == 3 else (*p, 0) for p in pts]
        if s.clip: pts = clip_poly(pts, s.clip)
        if len(pts) < 3: return
        scr = [s.P(*p) for p in pts]
        a, b, c, d = B[0] - A[0], C[0] - A[0], B[1] - A[1], C[1] - A[1]; det = a * d - b * c
        k = Image.new("1", s.im.size); ImageDraw.Draw(k).polygon(scr, fill=1); g = k.load()
        x0 = max(0, int(min(p[0] for p in scr)) - 1); x1 = min(s.im.width, int(max(p[0] for p in scr)) + 2)
        y0 = max(0, int(min(p[1] for p in scr)) - 1); y1 = min(s.im.height, int(max(p[1] for p in scr)) + 2)
        for y in range(y0, y1):
            for x in range(x0, x1):
                if g[x, y]:
                    ex, ey = x + .5 - A[0], y + .5 - A[1]
                    col = tex((d * ex - b * ey) / det, (a * ey - c * ex) / det, x, y)
                    if col: s.px[x, y] = MIX[col] + (255,)

    def line(s, p, q, c):
        if s.clip:
            seg = clip_poly([p, q], s.clip)
            if len(seg) < 2: return
            p, q = seg[0], seg[-1] if seg[-1] != seg[0] else seg[1]
        ImageDraw.Draw(s.im).line((s.P(*p), s.P(*q)), fill=MIX[c] + (255,))

    def dot(s, x, y, c):
        if s.clip: return  # 화면 좌표 점은 칸을 모른다. 조각을 나눌 때 이웃 픽셀의 조각을 따른다
        if 0 <= x < s.im.width and 0 <= y < s.im.height: s.px[int(x), int(y)] = MIX[c] + (255,)

    def sprite(s, img, base, X, Y):
        """작은 그림을 base 픽셀이 칸 공간 (X, Y) 바닥에 오게 붙인다. 조각을 가를 때는 (X, Y)가 든 칸에만 붙는다"""
        if s.clip and not (s.clip[0] <= X < s.clip[1] and s.clip[2] <= Y < s.clip[3]): return
        x, y = s.P(X, Y); s.im.alpha_composite(img, (round(x - base[0]), round(y - base[1])))

    def done(s, footprint):
        return s.im, footprint, (s.ox, s.oy + 8)


def thatch(lit, dark):
    """초가 이엉: 결이 처마에서 용마루로 흐르고, 5줄마다 새끼줄로 묶는다. 처마 끝은 들쭉날쭉"""
    def tex(u, v, x, y):
        if v < .06 and (x * 7 + y) % 3 == 0: return None
        if v < .1: return dark[2]
        col = int(u * 40)
        if (y + col * 3) % 6 == 0 and v > .2: return dark[1]
        c = (lit if hsh(col, 1) > .3 else dark)[1 if (y // 2 + col) % 3 else 0]
        return c if dith(x, y, .8) else dark[2] if v < .25 else c
    return tex


def earth_wall(lit):
    """흙벽: 바른 흙 위에 짚 섞인 얼룩"""
    a, b, c = ("s", "h", "b") if lit else ("b", "s", "B")
    return lambda u, v, x, y: b if (x * 5 + y * 3) % 11 == 0 else a if dith(x, y, .8) else c


def roof_hip(p, x0, y0, x1, y1, z, h, tex_l, tex_r, ridge=.3, thick=0, edge="BBK"):
    """우진각 지붕: 긴 쪽(X)을 따라 용마루. 뒤 면부터 그려 앞 면이 덮게 한다. thick: 처마 끝 두께(px)"""
    if thick:
        p.face([(x0, y1, z - thick), (x1, y1, z - thick), (x1, y1, z), (x0, y1, z)], lambda u, v, x, y: edge[0] if (x * 3 + y) % 4 else edge[1])
        p.face([(x1, y0, z - thick), (x1, y1, z - thick), (x1, y1, z), (x1, y0, z)], lambda u, v, x, y: edge[2])
    my = (y0 + y1) / 2; rx0 = x0 + (x1 - x0) * ridge if x1 - x0 > y1 - y0 else x0 + (y1 - y0) / 2
    rx1 = x1 - (rx0 - x0)
    R0, R1 = (rx0, my, z + h), (rx1, my, z + h)
    E00, E10, E11, E01 = (x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)
    p.face([E00, E10, R1, R0], tex_r, (E10, E00, R1))
    p.face([E00, R0, E01], tex_l, (E00, E01, R0))
    p.face([E10, E11, R1], tex_r, (E11, E10, R1))
    p.face([E01, E11, R1, R0], tex_l, (E01, E11, R0))
    return R0, R1, E01, E11, E10


def p_choga():
    """초가: 흙벽에 나무 기둥, 두툼한 이엉 지붕. 문은 앞(왼쪽 아래) 벽 가운데. 2×2칸"""
    p = Prop(88, 92, 44, 46)
    a, b, h = .25, 1.75, 22
    p.face([(a, b, 0), (b, b, 0), (b, b, h), (a, b, h)], earth_wall(True), ((a, b, 0), (b, b, 0), (a, b, h)))
    p.face([(b, a, 0), (b, b, 0), (b, b, h), (b, a, h)], earth_wall(False), ((b, b, 0), (b, a, 0), (b, b, h)))
    for X in (a, 1, b):  # 기둥
        p.line((X, b, 0), (X, b, h), "B")
    for Y in (a, 1):
        p.line((b, Y, 0), (b, Y, h), "K")
    # 문: 앞 벽 가운데, 널문과 문틀
    p.face([(.7, b, 0), (1.2, b, 0), (1.2, b, 16), (.7, b, 16)], lambda u, v, x, y: "B" if x % 3 == 0 else "b", ((.7, b, 0), (1.2, b, 0), (.7, b, 16)))
    p.line((.7, b, 16), (1.2, b, 16), "B")
    # 오른쪽 벽의 작은 살창
    p.face([(b, .7, 10), (b, 1.1, 10), (b, 1.1, 16), (b, .7, 16)], lambda u, v, x, y: "K" if x % 2 else "B", ((b, 1.1, 10), (b, .7, 10), (b, 1.1, 16)))
    L, D = "yss", "sbB"
    R0, R1, E01, E11, E10 = roof_hip(p, -.1, -.1, 2.1, 2.1, h + 2, 24, thatch(L, D), thatch(D, "bBB"), .36, 4)
    p.line(R0, R1, "b")
    return p.done([(0, 0), (1, 0), (0, 1), (1, 1)])


def p_pit_house():
    """반움집: 땅을 파고 지붕이 땅에 닿는 집. 둘레의 흙 둑과, 앞쪽 지붕에 낸 출입구. 출입구도 발자국 안에 든다. 2×2칸"""
    p = Prop(80, 68, 40, 32)
    p.face([(-.02, 1.98, 0), (1.98, 1.98, 0), (1.98, 1.98, 3), (-.02, 1.98, 3)], earth_wall(True), ((-.02, 1.98, 0), (1.98, 1.98, 0), (-.02, 1.98, 3)))
    p.face([(1.98, -.02, 0), (1.98, 1.98, 0), (1.98, 1.98, 3), (1.98, -.02, 3)], earth_wall(False), ((1.98, 1.98, 0), (1.98, -.02, 0), (1.98, 1.98, 3)))
    roof_hip(p, .02, .02, 1.94, 1.94, 3, 30, thatch("sbb", "bBB"), thatch("bBB", "BBK"), .5)
    # 꼭대기의 연기 구멍 덮개
    p.face([(.85, .98, 33), (1.15, .98, 33), (1.15, .98, 37), (.85, .98, 37)], lambda u, v, x, y: "B" if v < .5 else "b", ((.85, .98, 33), (1.15, .98, 33), (.85, .98, 37)))
    # 출입구: 앞쪽 지붕에 낸 작은 맞배 덧지붕과 어두운 구멍. 둑 안쪽(Y 1.98)에서 끝난다
    p.face([(.7, 1.9, 0), (1.3, 1.9, 0), (1.3, 1.9, 8), (1, 1.9, 12), (.7, 1.9, 8)], lambda u, v, x, y: "K" if .17 < u < .83 and v < .6 else "B" if u < .17 or u > .83 else "b", ((.7, 1.9, 0), (1.3, 1.9, 0), (.7, 1.9, 8)))
    p.face([(.62, 1.3, 11), (1, 1.3, 16), (1, 1.97, 13), (.62, 1.97, 8)], thatch("ssb", "bBB"), ((.62, 1.97, 8), (.62, 1.3, 11), (1, 1.97, 13)))
    p.face([(1, 1.3, 16), (1.38, 1.3, 11), (1.38, 1.97, 8), (1, 1.97, 13)], thatch("bBB", "BBK"), ((1.38, 1.97, 8), (1.38, 1.3, 11), (1, 1.97, 13)))
    return p.done([(0, 0), (1, 0), (0, 1), (1, 1)])


def giwa(lit):
    """기와: 처마에서 용마루로 내려오는 기와골, 처마 끝에 둥근 막새"""
    a, b, c = ("h", "H", "K") if lit else ("H", "K", "K")
    def tex(u, v, x, y):
        col = int(u * 26 + .5)
        if v < .07: return "w" if lit and col % 2 == 0 and (x + y) % 2 else b
        if v < .12: return c
        k = (u * 26) % 1
        return c if k < .18 else a if k < .55 else b
    return tex


def p_office():
    """기와를 얹은 관청: 흙 기단 위에 나무 기둥과 흰 흙벽, 곧은 처마의 우진각 기와지붕. 3×2칸"""
    p = Prop(120, 112, 52, 58)
    X0, X1, Y0, Y1, base, h = .1, 2.9, .1, 1.9, 6, 26
    # 기단: 다진 흙에 돌을 두른 낮은 단
    p.face([(X0 - .1, Y1 + .1, 0), (X1 + .1, Y1 + .1, 0), (X1 + .1, Y1 + .1, base), (X0 - .1, Y1 + .1, base)],
           lambda u, v, x, y: "B" if (x + (y % 4 == 0) * 2) % 6 == 0 or y % 4 == 0 else "h", ((X0 - .1, Y1 + .1, 0), (X1 + .1, Y1 + .1, 0), (X0 - .1, Y1 + .1, base)))
    p.face([(X1 + .1, Y0 - .1, 0), (X1 + .1, Y1 + .1, 0), (X1 + .1, Y1 + .1, base), (X1 + .1, Y0 - .1, base)],
           lambda u, v, x, y: "K" if (x + (y % 4 == 0) * 2) % 6 == 0 or y % 4 == 0 else "H", ((X1 + .1, Y1 + .1, 0), (X1 + .1, Y0 - .1, 0), (X1 + .1, Y1 + .1, base)))
    p.face([(X0 - .1, Y0 - .1, base), (X1 + .1, Y0 - .1, base), (X1 + .1, Y1 + .1, base), (X0 - .1, Y1 + .1, base)], lambda u, v, x, y: "s")
    a, b = X0 + .25, X1 - .25; c, d = Y0 + .25, Y1 - .25
    p.face([(a, d, base), (b, d, base), (b, d, base + h), (a, d, base + h)], lambda u, v, x, y: "w" if dith(x, y, .85) else "h", ((a, d, base), (b, d, base), (a, d, base + h)))
    p.face([(b, c, base), (b, d, base), (b, d, base + h), (b, c, base + h)], lambda u, v, x, y: "h" if dith(x, y, .7) else "H", ((b, d, base), (b, c, base), (b, d, base + h)))
    for i in range(5):  # 기둥과 창방
        X = a + (b - a) * i / 4; p.line((X, d, base), (X, d, base + h), "b"); p.line((X + .03, d, base), (X + .03, d, base + h), "B")
    for i in range(3):
        Y = c + (d - c) * i / 2; p.line((b, Y, base), (b, Y, base + h), "B")
    p.line((a, d, base + h - 3), (b, d, base + h - 3), "b"); p.line((b, c, base + h - 3), (b, d, base + h - 3), "B")
    # 가운데 칸 널문 두 짝, 양옆 살창
    m0, m1 = a + (b - a) / 4, a + (b - a) / 2
    p.face([(m0 + .05, d, base), (m1 + .2, d, base), (m1 + .2, d, base + 13), (m0 + .05, d, base + 13)],
           lambda u, v, x, y: "B" if x % 4 == 0 or abs(u - .5) < .05 else "b", ((m0 + .05, d, base), (m1 + .2, d, base), (m0 + .05, d, base + 13)))
    for q in (a + .1, m1 + .45):
        p.face([(q, d, base + 6), (q + .35, d, base + 6), (q + .35, d, base + 13), (q, d, base + 13)],
               lambda u, v, x, y: "K" if x % 2 else "b", ((q, d, base + 6), (q + .35, d, base + 6), (q, d, base + 13)))
    p.face([(b, c + .3, base + 6), (b, c + .8, base + 6), (b, c + .8, base + 13), (b, c + .3, base + 13)],
           lambda u, v, x, y: "K" if x % 2 else "B", ((b, c + .8, base + 6), (b, c + .3, base + 6), (b, c + .8, base + 13)))
    # 기와지붕: 처마는 곧게, 깊게 내민다
    R0, R1, E01, E11, E10 = roof_hip(p, X0 - .15, Y0 - .15, X1 + .15, Y1 + .15, base + h + 2, 16, giwa(True), giwa(False), .3, 2, "HKK")
    for q in range(3):  # 용마루: 검은 기와를 겹쳐 쌓는다
        p.line((R0[0], R0[1], R0[2] + q), (R1[0], R1[1], R1[2] + q), "K" if q != 1 else "H")
    p.line(E01, E11, "K"); p.line(E11, E10, "K")
    return p.done([(x, y) for y in range(2) for x in range(3)])


def box(p, x0, x1, y0, y1, z0, z1, front, side):
    """칸 공간 상자의 보이는 두 옆면(앞: Y=y1, 오른쪽: X=x1). front, side는 tex 함수"""
    p.face([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], front, ((x0, y1, z0), (x1, y1, z0), (x0, y1, z1)))
    p.face([(x1, y1, z0), (x1, y0, z0), (x1, y0, z1), (x1, y1, z1)], side, ((x1, y1, z0), (x1, y0, z0), (x1, y1, z1)))


def p_gate():
    """목조 성문: 토성 두께만큼 깊은 굵은 기둥 둘과 들보, 널문 두 짝, 그 위를 꼭 맞게 덮는 널지붕(맞배). X 방향 2칸"""
    p = Prop(80, 96, 28, 56)
    y0, y1, H = .1, .9, 38
    grain = lambda a, b: (lambda u, v, x, yy: b if x % 3 == 0 else a)
    for X in (0, 1.7):  # 기둥: 앞면은 밝고 옆면은 그늘
        box(p, X, X + .3, y0, y1, 0, H, grain("b", "B"), lambda u, v, x, yy: "B" if dith(x, yy, .7) else "K")
    def door(u, v, x, yy):
        if abs(u - .5) < .03: return "K"
        if abs(v - .25) < .05 or abs(v - .7) < .05: return "B" if x % 4 else "h"  # 띠장과 쇠못
        return "B" if x % 4 == 0 else "b" if dith(x, yy, .8) else "s"
    p.face([(.3, .6, 0), (1.7, .6, 0), (1.7, .6, H - 6), (.3, .6, H - 6)], door, ((.3, .6, 0), (1.7, .6, 0), (.3, .6, H - 6)))
    box(p, 0, 2, y0, y1, H - 6, H, lambda u, v, x, yy: "b" if v > .5 else "B" if v > .2 else "K", lambda u, v, x, yy: "B")  # 들보
    # 널지붕: 용마루는 X 방향, 처마는 기둥 앞뒤 끝과 같다
    my, zr = (y0 + y1) / 2, H + 10
    board = lambda lit: (lambda u, v, x, yy: "B" if int(u * 20) % 3 == 0 else ("s" if lit else "b") if dith(x, yy, .7) else ("b" if lit else "B"))
    p.face([(0, y1, H), (2.05, y1, H), (2.05, my, zr), (0, my, zr)], board(True), ((0, y1, H), (2.05, y1, H), (0, my, zr)))
    p.face([(2.05, y1, H), (2.05, y0, H), (2.05, my, zr)], lambda u, v, x, yy: "B" if dith(x, yy, .6) else "K")
    p.line((0, my, zr), (2.05, my, zr), "K"); p.line((0, y1, H), (2.05, y1, H), "B")
    return p.done([(0, 0), (1, 0)])


def jar_image(big=True):
    """붉은 갈색 흙으로 구운 독: 넓은 어깨에 두른 금, 두툼한 아가리, 왼쪽 위의 빛. 바닥 가운데가 (cx, 바닥)"""
    w, h = (20, 24) if big else (14, 17)
    im = Image.new("RGBA", (w, h)); px = im.load(); cx = (w - 1) / 2; top, bot = (4, 22) if big else (3, 16)
    R = 5.5 if big else 3.8; neck = 3 if big else 2.2; band = top + 5 if big else top + 3
    for y in range(top, bot):
        t = (y - top) / (bot - top); r = neck + R * math.sin(min(1, t * 1.15) * math.pi * .8 + .35)
        for x in range(w):
            dx = x - cx
            if abs(dx) <= r:
                sh = dx / max(r, 1) + (y - band) / 22
                c = "w" if sh < -.62 and top + 2 < y < band + 3 else "s" if sh < -.3 else "b" if sh < .45 else "B"
                if c == "s" and dith(x, y, .35): c = "b"
                if y == band and c != "w": c = "B" if c != "B" else "K"  # 어깨의 두른 금
                px[x, y] = MIX[c] + (255,)
    m0, m1 = round(cx - neck - 1.5), round(cx + neck + 1.5)
    for x in range(m0, m1 + 1): px[x, top - 1] = MIX["B" if x in (m0, m1) else "s" if x < cx else "b"] + (255,)  # 아가리 테
    for x in range(m0 + 1, m1): px[x, top - 2] = MIX["b" if x < cx + 1 else "B"] + (255,)
    for x in range(m0 + 2, m1 - 1): px[x, top - 1] = MIX["K"] + (255,)  # 아가리 속
    for x in range(round(cx - R + 1), round(cx + R)): px[x, bot] = MIX["K"] + (255,)
    return im, (round(cx), bot)


def p_jar():
    """큰 독 하나. 1칸"""
    im, (x, y) = jar_image(True)
    p = Prop(28, 30, 14, 20); p.sprite(im, (x, y), .5, .5)
    return p.done([(0, 0)])


def p_jar_sunk():
    """땅에 묻은 독: 어깨까지 묻고 둘레에 흙을 돋우고, 짚 뚜껑을 덮었다. 1칸"""
    p = Prop(28, 20, 14, 6)
    im, (x, y) = jar_image(True)
    p.sprite(im.crop((0, 0, 20, 12)), (x, 11), .5, .5)
    cx, cy = p.Pi(.5, .5)
    for dy in range(-3, 4):  # 돋운 흙 둔덕
        for dx in range(-11, 12):
            if (dx / 11) ** 2 + (dy / 3.5) ** 2 <= 1 and not (dy < 0 and abs(dx) < 8):
                p.dot(cx + dx, cy + dy, "s" if dx < -3 and dy < 1 else "b" if dith(dx + 40, dy + 40, .6) else "B")
    for dx in range(-5, 6):  # 짚 뚜껑
        for dy in range(-2, 1):
            p.dot(cx + dx, cy - 11 + dy, "y" if (dx + dy) % 3 else "s" if dx < 0 else "b")
    p.dot(cx, cy - 13, "b")
    return p.done([(0, 0)])


def p_jars_row():
    """늘어놓은 독: 크고 작은 독 다섯이 X 방향으로 줄지어 섰다. 2칸"""
    p = Prop(76, 48, 22, 24)
    for X, Y, big in ((.25, .45, True), (.75, .6, False), (1.2, .4, True), (1.6, .62, False), (1.78, .3, False)):
        im, base = jar_image(big); p.sprite(im, base, X, Y)
    return p.done([(0, 0), (1, 0)])


def rammed(zf, cut=None, H=32, top="lg", tufts=26, seed="rampart"):
    """판축 흙 둑 한 칸을 높이 함수 zf(X, Y)로 그린다. 앞 비탈은 밝은 켜, 오른쪽 비탈은 그늘진 켜, 윗면은 top 두 색(풀이나 이엉).
    한 칸씩 이어 놓으면 뒤 칸의 잘린 끝면을 앞 칸이 덮는다. cut: 이어지는 끝면 쪽('x'나 'y')"""
    p = Prop(64, 64, 32, 40); N = 40
    def layers(lit, x, y, z):
        k = int(z) // 2  # 두 픽셀마다 한 켜. 켜 사이 금은 드문드문 끊긴다
        if int(z) % 2 == 0 and hsh(k, x // 5) > .45: return "B" if lit else "K"
        c = ("s" if k % 3 else "b") if lit else ("b" if k % 3 else "B")
        return c if dith(x, y, .85) else "b" if lit else "B"
    pts = sorted((((i + .5) / N, (j + .5) / N) for i in range(N) for j in range(N)), key=lambda q: q[0] + q[1])
    e = .5 / N
    for X, Y in pts:
        z = zf(X, Y)
        if z < .5: continue
        gx, gy = p.P(X, Y)
        dzx, dzy = zf(X + e, Y) - zf(X - e, Y), zf(X, Y + e) - zf(X, Y - e)
        side = "top" if z >= H - .01 else "front" if -dzy >= -dzx else "right"
        end = cut == "x" and X > 1 - 1 / N and "right" or cut == "y" and Y > 1 - 1 / N and "front"
        for yy in range(round(gy - z), round(gy)):
            hz = gy - yy
            kind = side if yy == round(gy - z) or not end else end
            c = (top[0] if dith(round(gx), yy, .3) else top[1]) if kind == "top" else layers(kind == "front", round(gx), yy, hz)
            p.dot(round(gx), yy, c)
    rnd = random.Random(f"{seed}{cut}")  # 문자열 시드는 실행마다 같다(hash()는 실행마다 바뀐다)
    for _ in range(tufts):  # 비탈에 붙은 풀포기
        X, Y = rnd.random(), rnd.random(); z = zf(X, Y)
        if 3 < z < H - 2:
            x, y = p.P(X, Y, z); p.dot(x, y, "G"); p.dot(x + 1, y - 1, "g"); p.dot(x - 1, y - 1, "G")
    return p.done([(0, 0)])


def ridge(t, H=32):
    """판축 둑의 단면: 밑은 칸 폭(0..1), 윗면은 .3..7"""
    return H * max(0, min(1, min(t, 1 - t) / .3))


def p_earth_wall():
    """토성 한 칸(X 방향으로 잇는다): 흙을 켜켜이 다져 쌓은 사다리꼴 둑, 위에 풀이 덮였다"""
    return rammed(lambda X, Y: ridge(Y), "x")


def p_earth_wall_y():
    """토성 한 칸(Y 방향으로 잇는다)"""
    return rammed(lambda X, Y: ridge(X), "y")


def p_earth_wall_corner():
    """토성의 뒤 모서리: X 방향 둑과 Y 방향 둑이 만나는 칸. (0, 0)에 두고 오른쪽 아래로 earth_wall, 왼쪽 아래로 earth_wall_y를 잇는다"""
    def zf(X, Y):  # 높이는 L자 가운데 줄(한가운데에서 오른쪽 아래와 왼쪽 아래로)까지의 거리로 정한다. 바깥 모서리는 둥글다
        d = min(math.hypot(max(.5 - X, 0), Y - .5), math.hypot(X - .5, max(.5 - Y, 0)))
        return 32 * max(0, min(1, (.5 - d) / .3))
    return rammed(zf, seed="corner")


def low_ridge(t, H=15):
    """흙담의 단면: 밑은 .25..75, 윗면은 .37..63"""
    return H * max(0, min(1, min(t - .25, .75 - t) / .12))


def mud_wall(axis):
    """흙담 한 칸: 마을 집과 마당을 두르는 낮은 흙 담. 켜켜이 다진 흙 위에 이엉을 얹었다. 토성(earth_wall)보다 훨씬 낮고 얇다"""
    zf = (lambda X, Y: low_ridge(Y)) if axis == "x" else (lambda X, Y: low_ridge(X))
    return rammed(zf, axis, H=15, top="ys", tufts=8, seed="mud")


def p_mud_wall(): return mud_wall("x")
def p_mud_wall_y(): return mud_wall("y")


def run(axis, a, b):
    """X 방향 조각의 칸 공간 점 (a, b)를 axis가 'y'면 Y 방향으로 돌린다"""
    return (a, b) if axis == "x" else (b, a)


def fence(axis):
    """나무 울타리 한 칸: 말뚝 넷과 가로대 두 줄. 걸을 수 없는 풀숲과 마당을 가른다"""
    p = Prop(48, 40, 24, 22)
    lit = axis == "x"
    for i in range(4):
        X = .06 + i * .25
        q = [(*run(axis, X, .5), 0), (*run(axis, X + .08, .5), 0), (*run(axis, X + .08, .5), 13), (*run(axis, X, .5), 13)]
        p.face(q, lambda u, v, x, yy: ("s" if u < .5 else "b") if lit else ("b" if u < .5 else "B"))
        x0, y0 = p.P(*run(axis, X + .04, .5), 13); p.dot(x0, y0, "w")
    for z in (4, 9):
        q = [(*run(axis, 0, .52), z), (*run(axis, 1, .52), z), (*run(axis, 1, .52), z + 2), (*run(axis, 0, .52), z + 2)]
        p.face(q, lambda u, v, x, yy: ("b" if v > .5 else "B") if lit else "B")
    return p.done([(0, 0)])


def stockade(axis):
    """목책 한 칸: 끝을 깎은 통나무를 촘촘히 세우고 새끼로 엮었다"""
    p = Prop(48, 64, 24, 46)
    lit = axis == "x"
    for i in range(4):
        X, h = .02 + i * .245, 26 + (i * 5) % 4
        a, b = run(axis, X, .5), run(axis, X + .22, .5); m = run(axis, X + .11, .5)
        body = lambda u, v, x, yy: ("s" if u < .3 else "b" if u < .7 else "B") if lit else ("b" if u < .3 else "B" if u < .7 else "K")
        p.face([(*a, 0), (*b, 0), (*b, h), (*a, h)], body)
        p.face([(*a, h), (*b, h), (*m, h + 6)], lambda u, v, x, yy: "h" if u < .5 else "b")  # 깎은 끝
    for z in (7, 19):
        q = [(*run(axis, 0, .53), z), (*run(axis, 1, .53), z), (*run(axis, 1, .53), z + 1), (*run(axis, 0, .53), z + 1)]
        p.face(q, lambda u, v, x, yy: "l" if x % 3 else "B")
    return p.done([(0, 0)])


def p_well():
    """우물: 통나무를 井자로 짠 틀, 안의 검은 물, 옆에 두레박. 1칸"""
    p = Prop(40, 32, 20, 14)
    h = 8
    log = lambda lit: (lambda u, v, x, y: "B" if int(v * h) % 4 == 3 else ("s" if lit else "b") if dith(x, y, .55) else ("b" if lit else "B"))
    p.face([(.1, .3, 0), (.9, .3, 0), (.9, .3, h), (.1, .3, h)], log(False), ((.1, .3, 0), (.9, .3, 0), (.1, .3, h)))
    p.face([(.3, .1, 0), (.3, .9, 0), (.3, .9, h), (.3, .1, h)], log(True), ((.3, .9, 0), (.3, .1, 0), (.3, .9, h)))
    p.face([(.3, .3, h - 1), (.75, .3, h - 1), (.75, .75, h - 1), (.3, .75, h - 1)], lambda u, v, x, y: "n" if (x + 2 * y) % 7 == 0 else "N")
    for pts in ([(.3, .05, h), (.3, .95, h), (.1, .95, h), (.1, .05, h)], [(.05, .1, h), (.95, .1, h), (.95, .3, h), (.05, .3, h)],
                [(.75, .05, h), (.95, .05, h), (.95, .95, h), (.75, .95, h)], [(.05, .75, h), (.95, .75, h), (.95, .95, h), (.05, .95, h)]):
        p.face(pts, lambda u, v, x, y: "s" if dith(x, y, .5) else "b")
    p.face([(.05, .95, 0), (.95, .95, 0), (.95, .95, h), (.05, .95, h)], log(True), ((.05, .95, 0), (.95, .95, 0), (.05, .95, h)))
    p.face([(.95, .05, 0), (.95, .95, 0), (.95, .95, h), (.95, .05, h)], log(False), ((.95, .95, 0), (.95, .05, 0), (.95, .95, h)))
    for X, Y in ((.05, .95), (.95, .95), (.95, .05)):
        x, y = p.P(X, Y, h); p.dot(x, y - 1, "w"); p.dot(x, y, "b")
    x, y = p.P(.95, .55, 0); x += 4  # 두레박과 줄: 칸 안, 오른쪽 통나무 곁
    for dy in range(5):
        for dx in range(-2, 3): p.dot(x + dx, y - dy, "B" if dx == 2 or dy == 0 or dy == 4 else "b" if dx < 1 else "s")
    p.dot(x - 1, y - 5, "B"); p.dot(x - 1, y - 6, "B"); p.dot(x, y - 7, "B")
    return p.done([(0, 0)])


def p_tree():
    """느티나무: 굵은 줄기와 둥근 잎 덩이 셋. 1칸"""
    p = Prop(48, 72, 24, 62)
    cx, cy = p.Pi(.5, .5)
    shade(p.im, [("p", [(cx - 3, cy), (cx - 2, cy - 22), (cx + 2, cy - 22), (cx + 3, cy), (cx + 5, cy + 1), (cx - 5, cy + 1)])], "bBK", "K", reach=5)
    shade(p.im, [("l", [(cx, cy - 18), (cx - 7, cy - 28)], 2), ("l", [(cx, cy - 20), (cx + 7, cy - 30)], 2)], "bBK", "K", reach=4)
    for ex, ey, rx, ry in ((-9, -36, 10, 9), (8, -38, 10, 9), (-1, -48, 12, 10), (0, -31, 9, 6)):
        shade(p.im, [("e", (cx + ex - rx, cy + ey - ry, cx + ex + rx, cy + ey + ry))], ["l", "lg", "g", "gG", "G"], "K", reach=12)
    rnd = random.Random(5)
    for _ in range(60):  # 잎 결: 밝은 쪽엔 빛, 그늘 쪽엔 어두운 잎
        x, y = cx + rnd.randint(-18, 18), cy + rnd.randint(-58, -24)
        if p.px[x, y][3] and p.px[x, y][:3] != MIX["K"]:
            lit = x - cx + (y - cy + 40) < -4
            p.dot(x, y, "y" if lit and rnd.random() < .3 else "l" if lit else "G"); p.dot(x + 1, y + 1, "g" if lit else "K")
    return p.done([(0, 0)])


def p_pine():
    """소나무: 살짝 굽은 붉은 갈색 줄기, 옆으로 퍼진 납작한 솔잎 층 셋과 꼭대기 한 덩이. 1칸"""
    p = Prop(48, 80, 24, 68)
    cx, cy = p.Pi(.5, .5)
    rnd = random.Random(11)
    bend = lambda t: round(-3.5 * math.sin(math.pi * min(t, 44) / 44) + max(0, t - 30) * .12)
    for t in range(58):  # 줄기: 밝은 왼쪽, 붉은 가운데, 그늘진 오른쪽. 군데군데 갈라진 껍질
        x, half = cx + bend(t), 3 if t < 3 else 2 if t < 36 else 1
        for dx in range(-half, half + 1):
            c = "b" if dx == -half else "B" if dx == half else "R"
            if (t + 2 * dx) % 7 == 0 and dx > -half: c = "B"
            p.dot(x + dx, cy - t, c)
    for ex, t in ((-9, 20), (9, 32)):  # 층을 받치는 가지
        ImageDraw.Draw(p.im).line((cx + bend(t - 5), cy - t + 5, cx + ex, cy - t), fill=MIX["R"] + (255,), width=2)
    # (가운데 x, 밑변 높이, 반폭, 두께): 층 사이로 줄기가 보인다
    for ex, t, rx, hh in ((-5, 21, 12, 6), (4, 33, 15, 7), (-2, 45, 12, 6), (2, 56, 8, 6)):
        for dx in range(-rx, rx + 1):
            x = cx + ex + dx
            top = t + max(1, round(hh * math.sqrt(1 - (dx / (rx + 1)) ** 2))) + rnd.randint(-1, 0)
            low = t - (1 if (dx + rx) % 3 == 1 else 0)  # 아래로 늘어진 솔잎 끝
            for z in range(low, top + 1):
                lit = dx < rx // 3
                if z >= top - 1: c = "g" if lit else "G"
                elif z <= t + 1: c = "K" if z == t + 1 and (dx + z) % 2 else "G"
                else: c = "g" if (dx + 2 * z) % 5 == 0 or (lit and (dx - z) % 6 == 0) else "G"
                if z == top and lit and (dx % 4) == 0: c = "l"
                p.dot(x, cy - z, c)
    return p.done([(0, 0)])


def p_shop_front():
    """도구상: 앞이 트인 초가 가게. 처마 밑 좌판에 독과 천 묶음을 늘어놓고, 문 곁에 천 깃발을 세웠다. 문은 앞 벽 오른쪽. 2×2칸"""
    p = Prop(92, 100, 46, 56)
    a, b, f, h = .15, 1.85, 1.3, 22
    p.face([(a, f, 0), (b, f, 0), (b, f, h), (a, f, h)], earth_wall(True), ((a, f, 0), (b, f, 0), (a, f, h)))
    p.face([(b, a, 0), (b, f, 0), (b, f, h), (b, a, h)], earth_wall(False), ((b, f, 0), (b, a, 0), (b, f, h)))
    # 트인 앞: 어두운 가게 안과 선반, 오른쪽에 드나드는 문
    p.face([(.3, f, 3), (1.15, f, 3), (1.15, f, 18), (.3, f, 18)], lambda u, v, x, y: "b" if int(v * 15) % 5 == 0 else "K" if (x + y) % 5 else "H", ((.3, f, 3), (1.15, f, 3), (.3, f, 18)))
    p.face([(1.35, f, 0), (1.75, f, 0), (1.75, f, 17), (1.35, f, 17)], lambda u, v, x, y: "K" if .1 < u < .9 else "B", ((1.35, f, 0), (1.75, f, 0), (1.35, f, 17)))
    for X in (a, 1.25, b): p.line((X, f, 0), (X, f, h), "B")
    # 처마를 앞으로 길게 내어 좌판을 덮는다
    roof_hip(p, -.05, -.05, 2.05, 1.95, h + 2, 22, thatch("yss", "sbB"), thatch("sbB", "bBB"), .36, 3)
    # 좌판: 낮은 널 탁자
    box(p, .2, 1.15, 1.45, 1.9, 0, 6, lambda u, v, x, y: "B" if x % 4 == 0 else "b", lambda u, v, x, y: "B")
    p.face([(.2, 1.45, 6), (1.15, 1.45, 6), (1.15, 1.9, 6), (.2, 1.9, 6)], lambda u, v, x, y: "s" if dith(x, y, .6) else "b")
    for X, Y, big in ((.35, 1.62, False), (.62, 1.58, False)):
        im, base = jar_image(big); p.sprite(im, (base[0], base[1] + 6), X, Y)
    for X, cols in ((.85, "cnN"), (1.02, "rRR")):  # 천 묶음
        box(p, X - .08, X + .08, 1.5, 1.8, 6, 12, lambda u, v, x, y, c=cols: c[0] if v > .5 else c[1], lambda u, v, x, y, c=cols: c[2])
        p.face([(X - .08, 1.5, 12), (X + .08, 1.5, 12), (X + .08, 1.8, 12), (X - .08, 1.8, 12)], lambda u, v, x, y, c=cols: c[0])
    # 천 깃발: 문 곁 장대에 늘어뜨린 천. 처마 밑에 다 들어가 지붕 위로 나오지 않는다
    box(p, 1.86, 1.92, 1.82, 1.88, 0, 18, lambda u, v, x, y: "b", lambda u, v, x, y: "B")
    p.face([(1.9, 1.85, 18), (1.9, 1.85, 6), (1.9, 1.62, 5), (1.9, 1.62, 18)], lambda u, v, x, y: "w" if abs(v - .5) < .12 else "y" if u > .15 else "b", ((1.9, 1.85, 5), (1.9, 1.62, 5), (1.9, 1.85, 18)))
    return p.done([(0, 0), (1, 0), (0, 1), (1, 1)])


def p_tent():
    """막사: 장대 둘에 천을 걸친 맞배 천막. 앞(오른쪽) 끝에 걷어 올린 출입구, 꼭대기에 작은 노란 깃발. 2×2칸"""
    p = Prop(84, 84, 42, 52)
    y0, y1, X0, X1, H = .15, 1.85, .1, 1.9, 30
    my = (y0 + y1) / 2
    cloth = lambda lit: (lambda u, v, x, y: "b" if int(u * 12) % 4 == 0 else ("w" if lit else "h") if dith(x, y, .6 if lit else .3) else ("h" if lit else "H"))
    p.face([(X0, y1, 0), (X1, y1, 0), (X1, my, H), (X0, my, H)], cloth(True), ((X0, y1, 0), (X1, y1, 0), (X0, my, H)))
    p.face([(X1, y1, 0), (X1, y0, 0), (X1, my, H)], lambda u, v, x, y: "H" if dith(x, y, .5) else "h", ((X1, y1, 0), (X1, y0, 0), (X1, my, H)))
    p.face([(X1, my + .35, 0), (X1, my - .35, 0), (X1, my, 18)], lambda u, v, x, y: "K")  # 출입구
    p.face([(X1, my + .35, 0), (X1, my + .5, 0), (X1, my + .1, 14)], lambda u, v, x, y: "h")  # 걷어 맨 자락
    p.line((X0, my, H), (X1, my, H), "B")
    for X in (X0 + .02, X1 - .02): p.line((X, my, H), (X, my, H + 5), "B")
    for X in (.5, 1.3):  # 천을 누르는 끈과 말뚝
        p.line((X, y1, 0), (X, my, H), "b")
    x, y = p.P(X1 - .02, my, H + 5)
    for dy in range(4):
        for dx in range(1, 7 - dy): p.dot(x + dx, y + dy - 1, "y" if dy < 3 else "b")
    return p.done([(0, 0), (1, 0), (0, 1), (1, 1)])


def p_stockade(): return stockade("x")
def p_stockade_y(): return stockade("y")
def p_fence(): return fence("x")
def p_fence_y(): return fence("y")


def p_pillar():
    """궁의 기둥: 다듬은 주춧돌 위에 붉게 칠한 둥근 나무 기둥, 위에 받침 나무. 1칸"""
    p = Prop(32, 92, 16, 80)
    box(p, .2, .8, .2, .8, 0, 5, lambda u, v, x, y: "h" if dith(x, y, .7) else "H", lambda u, v, x, y: "H" if dith(x, y, .6) else "B")
    p.face([(.2, .2, 5), (.8, .2, 5), (.8, .8, 5), (.2, .8, 5)], lambda u, v, x, y: "w" if dith(x, y, .3) else "h")
    cx, cy = p.Pi(.5, .5, 5)
    for y in range(cy - 66, cy + 1):
        for dx in range(-4, 5):
            c = "y" if dx == -3 and (y // 2) % 3 == 0 else "r" if dx < -1 else "R" if dx < 2 else "K" if dx == 4 else "R" if dith(cx + dx, y, .4) else "K"
            p.dot(cx + dx, y, c)
    box(p, .15, .85, .15, .85, 71, 76, lambda u, v, x, y: "b", lambda u, v, x, y: "B")
    p.face([(.15, .15, 76), (.85, .15, 76), (.85, .85, 76), (.15, .85, 76)], lambda u, v, x, y: "s")
    return p.done([(0, 0)])


def p_dais():
    """단: 궁 안에 나무로 짜 올린 낮은 단. 붉은 테를 두르고 위는 왕골 돗자리, 앞 가운데에 디딤 한 단. 2×2칸"""
    p = Prop(72, 48, 36, 20)
    H = 10
    box(p, 0, 2, 0, 1.75, 0, H, lambda u, v, x, y: "R" if v > .75 or v < .2 else "b" if x % 6 else "B", lambda u, v, x, y: "K" if v > .75 or v < .2 else "B")
    mat = tile("mat")
    def top(u, v, x, y):
        X, Y = 2 * u, 1.75 * v
        if X < .08 or X > 1.92 or Y < .08 or Y > 1.67: return "y"
        q = mat.getpixel((x % 32, y % 16))
        return next((k for k, c in MIX.items() if c == q[:3]), "h") if q[3] else "h"
    p.face([(0, 0, H), (2, 0, H), (2, 1.75, H), (0, 1.75, H)], top, ((0, 0, H), (2, 0, H), (0, 1.75, H)))
    box(p, .7, 1.3, 1.75, 1.98, 0, 5, lambda u, v, x, y: "b" if v > .3 else "B", lambda u, v, x, y: "B")
    p.face([(.7, 1.75, 5), (1.3, 1.75, 5), (1.3, 1.98, 5), (.7, 1.98, 5)], lambda u, v, x, y: "s")
    return p.done([(0, 0), (1, 0), (0, 1), (1, 1)])


def p_daebed():
    """좌상(낮은 평상): 다리가 짧은 검붉은 칠 평상, 뒤와 양옆에 낮은 난간, 위에 노란 방석. 안악 3호분 벽화의 좌상을 참고만 했다. X 방향 2칸"""
    p = Prop(76, 56, 22, 30)
    X0, X1, Y0, Y1, H = .05, 1.95, .1, .9, 9
    lacq = lambda u, v, x, y: "K" if v < .4 and .08 < u % (1 / 3) * 3 < .92 else "R" if v > .7 else "R" if dith(x, y, .5) else "K"
    box(p, X0, X1, Y0, Y1, 0, H, lacq, lambda u, v, x, y: "K" if v < .4 and .15 < u < .85 else "K" if dith(x, y, .5) else "R")
    p.face([(X0, Y0, H), (X1, Y0, H), (X1, Y1, H), (X0, Y1, H)], lambda u, v, x, y: "r" if dith(x, y, .25) else "R")
    rail = lambda u, v, x, y: "y" if v > .8 else "R" if int(u * 18) % 3 else "K"
    p.face([(X0, Y0, H), (X1, Y0, H), (X1, Y0, H + 9), (X0, Y0, H + 9)], rail, ((X0, Y0, H), (X1, Y0, H), (X0, Y0, H + 9)))
    for X in (X0 + .02, X1 - .02):
        p.face([(X, Y0, H), (X, Y1 - .2, H), (X, Y1 - .2, H + 6), (X, Y0, H + 6)], lambda u, v, x, y: "y" if v > .75 else "K" if X > 1 else "R", ((X, Y1 - .2, H), (X, Y0, H), (X, Y1 - .2, H + 6)))
    box(p, .65, 1.35, .3, .8, H, H + 3, lambda u, v, x, y: "y" if v > .4 else "b", lambda u, v, x, y: "b")
    p.face([(.65, .3, H + 3), (1.35, .3, H + 3), (1.35, .8, H + 3), (.65, .8, H + 3)], lambda u, v, x, y: "y" if dith(x, y, .8) else "w")
    return p.done([(0, 0), (1, 0)])


def curtain(axis):
    """장막 한 칸: 가로 장대에 드리운 붉은 휘장. 위에 노란 띠, 주름은 세로로 진다. 잇대어 궁 안의 벽으로 쓴다"""
    p = Prop(48, 84, 24, 68)
    lit = axis == "x"
    H = 58
    def cloth(u, v, x, y):
        if v > .9: return "y" if (x // 2) % 2 else "b"
        if v > .86: return "B"
        k = (u * 6) % 1
        c = ("r" if k < .4 else "R" if k < .8 else "K") if lit else ("R" if k < .4 else "K" if k < .8 else "R")
        return c if v > .04 or x % 2 else "y"
    a, b = run(axis, 0, .5), run(axis, 1, .5)
    p.face([(*a, 0), (*b, 0), (*b, H), (*a, H)], cloth, ((*a, 0), (*b, 0), (*a, H)))
    p.line((*a, H + 1), (*b, H + 1), "B")
    return p.done([(0, 0)])


def p_curtain(): return curtain("x")
def p_curtain_y(): return curtain("y")


def p_screen():
    """병풍: 여섯 폭을 지그재그로 세운 병풍. 검은 테에 흰 바탕, 먹으로 그린 산과 소나무. X 방향 2칸"""
    p = Prop(76, 64, 22, 40)
    H = 30
    for i in range(6):
        Xa, Xb = .05 + i * .315, .05 + (i + 1) * .315
        Ya, Yb = (.4, .62) if i % 2 == 0 else (.62, .4)
        lit = i % 2 == 0
        def panel(u, v, x, y, i=i, lit=lit):
            if u < .06 or u > .94 or v < .06 or v > .94: return "K" if not lit else "B"
            hill = .5 - .35 * abs(((u + i * .37) % 1) - .5) * 2
            if v < hill and v > hill - .08: return "H"
            if v < hill: return "h" if lit else "H" if dith(x, y, .4) else "h"
            return ("w" if dith(x, y, .8) else "h") if lit else "h"
        p.face([(Xa, Ya, 0), (Xb, Yb, 0), (Xb, Yb, H), (Xa, Ya, H)], panel, ((Xa, Ya, 0), (Xb, Yb, 0), (Xa, Ya, H)))
    return p.done([(0, 0), (1, 0)])


def p_lamp():
    """등잔: 둥근 받침 위 긴 대, 꼭대기 접시에 불꽃. 1칸"""
    p = Prop(24, 52, 12, 42)
    cx, cy = p.Pi(.5, .5)
    for dx in range(-4, 5):
        for dy in range(-2, 2):
            if (dx / 4.5) ** 2 + ((dy + .5) / 2) ** 2 <= 1: p.dot(cx + dx, cy + dy, "b" if dx < 0 and dy < 0 else "B")
    for y in range(cy - 28, cy - 1): p.dot(cx, y, "b"); p.dot(cx + 1, y, "B")
    for dx in range(-3, 5): p.dot(cx + dx, cy - 29, "b" if dx < 1 else "B")
    for dx in range(-2, 4): p.dot(cx + dx, cy - 30, "s" if dx < 1 else "b")
    for x, y, c in ((0, -31, "y"), (1, -31, "y"), (0, -32, "y"), (1, -32, "w"), (1, -33, "y"), (0, -34, "r")):
        p.dot(cx + x, cy + y, c)
    return p.done([(0, 0)])


def p_banner():
    """깃발: 긴 장대에 가로대를 대고 늘어뜨린 노란 깃(백제). 끝이 두 갈래. 1칸"""
    p = Prop(32, 84, 12, 74)
    cx, cy = p.Pi(.5, .5)
    for y in range(cy - 62, cy + 1): p.dot(cx, y, "b"); p.dot(cx + 1, y, "B")
    p.dot(cx, cy - 63, "y"); p.dot(cx + 1, cy - 63, "y"); p.dot(cx, cy - 64, "w")
    for dx in range(0, 12): p.dot(cx + dx, cy - 58, "B")
    for dy in range(0, 26):
        for dx in range(1, 12):
            if dy > 22 and 4 < dx < 8: continue  # 두 갈래 끝
            c = "b" if dx == 11 or dy == 25 or dy > 22 and dx in (4, 8) else "w" if dx == 1 or dy == 0 else "y" if dith(cx + dx, dy, .85 - dy * .012) else "b"
            if 9 < dy < 14 and 3 < dx < 9: c = "r" if (dx + dy) % 2 else "R"  # 가운데의 붉은 표
            p.dot(cx + dx, cy - 57 + dy, c)
    return p.done([(0, 0)])


def p_shelf():
    """선반: 뒤 판에 널 세 단, 단마다 작은 독과 보따리. 벽에 붙여 X 방향으로 놓는다. 1칸"""
    p = Prop(40, 64, 20, 50)
    Y0, Y1, H = .15, .55, 40
    p.face([(0, Y0, 0), (1, Y0, 0), (1, Y0, H), (0, Y0, H)], lambda u, v, x, y: "K" if (x + y) % 4 else "B", ((0, Y0, 0), (1, Y0, 0), (0, Y0, H)))
    p.face([(1, Y0, 0), (1, Y1, 0), (1, Y1, H), (1, Y0, H)], lambda u, v, x, y: "B", ((1, Y1, 0), (1, Y0, 0), (1, Y1, H)))
    rnd = random.Random(3)
    for z in (1, 14, 27):
        p.face([(0, Y0, z), (1, Y0, z), (1, Y1, z), (0, Y1, z)], lambda u, v, x, y: "s" if dith(x, y, .6) else "b")
        box(p, 0, 1, Y0, Y1, z - 2, z, lambda u, v, x, y: "b", lambda u, v, x, y: "B")
        for X in (.2, .45, .72):
            x, y = p.P(X, .35, z); kind = rnd.randrange(3)
            if kind == 0:  # 작은 독
                for dy in range(7):
                    r = [1, 2, 3, 3, 3, 2, 2][dy]
                    for dx in range(-r, r + 1): p.dot(x + dx, y - 1 - dy, "K" if dy == 6 and abs(dx) < 2 else "s" if dx < 0 else "b" if dx < 2 else "B")
            elif kind == 1:  # 보따리
                for dy in range(5):
                    for dx in range(-3, 4): p.dot(x + dx, y - 1 - dy, "y" if dx < 0 else "b" if dx < 3 else "B")
                p.dot(x, y - 6, "b")
            else:  # 둥근 그릇 포개기
                for dy in range(3):
                    for dx in range(-4, 5): p.dot(x + dx, y - 1 - dy, "h" if dx < 0 else "H")
    for X in (0, 1):
        box(p, X - .04 if X else 0, X if X else .06, Y1 - .05, Y1, 0, H + 2, lambda u, v, x, y: "b", lambda u, v, x, y: "B")
    return p.done([(0, 0)])


def p_chest():
    """궤짝: 널로 짠 상자에 쇠띠를 두르고 자물쇠를 채웠다. 1칸"""
    p = Prop(36, 32, 18, 16)
    X0, X1, Y0, Y1, H = .15, .85, .25, .75, 13
    band = lambda lit: (lambda u, v, x, y: "H" if abs(u - .2) < .06 or abs(u - .8) < .06 or v > .75 and v < .85 else ("b" if lit else "B") if x % 4 else "B")
    box(p, X0, X1, Y0, Y1, 0, H, band(True), band(False))
    p.face([(X0, Y0, H), (X1, Y0, H), (X1, Y1, H), (X0, Y1, H)], lambda u, v, x, y: "H" if abs(u - .2) < .06 or abs(u - .8) < .06 else "s" if dith(x, y, .5) else "b")
    x, y = p.P(.5, Y1, 9); p.dot(x, y, "y"); p.dot(x + 1, y, "y"); p.dot(x, y + 1, "b"); p.dot(x + 1, y + 1, "K")
    return p.done([(0, 0)])


def p_cloth():
    """천 묶음: 접어 쌓은 베와 비단 필, 위에 말아 둔 한 필. 1칸"""
    p = Prop(36, 40, 18, 24)
    z = 0
    for cols, d in (("hhH", .05), ("cnN", .1), ("yby", .08), ("rRR", .14)):
        X0, X1, Y0, Y1 = .15 + d, .85 - d, .25 + d / 2, .75 - d / 2
        box(p, X0, X1, Y0, Y1, z, z + 5, lambda u, v, x, y, c=cols: c[0] if v > .6 else c[1], lambda u, v, x, y, c=cols: c[2] if v > .4 else "K")
        p.face([(X0, Y0, z + 5), (X1, Y0, z + 5), (X1, Y1, z + 5), (X0, Y1, z + 5)], lambda u, v, x, y, c=cols: c[0] if dith(x, y, .8) else c[1])
        z += 5
    x, y = p.P(.5, .5, z)  # 말아 둔 흰 베
    for dy in range(4):
        for dx in range(-6, 7): p.dot(x + dx, y - dy, "w" if dy > 1 and dx < 4 else "h" if dx < 5 else "H")
    p.dot(x + 6, y - 2, "B"); p.dot(x + 6, y - 1, "B")
    return p.done([(0, 0)])


def p_iron_bars():
    """덩이쇠 더미: 납작한 도끼꼴 쇠판을 엇갈려 쌓았다(가야와 오가는 철). 1칸"""
    p = Prop(36, 32, 18, 18)
    z = 0
    for layer in range(4):
        for i in range(3):
            if layer % 2 == 0: X0, X1, Y0, Y1 = .15, .85, .22 + i * .2, .36 + i * .2
            else: X0, X1, Y0, Y1 = .22 + i * .2, .36 + i * .2, .15, .85
            box(p, X0, X1, Y0, Y1, z, z + 2, lambda u, v, x, y: "h" if v > .5 else "H", lambda u, v, x, y: "K")
            p.face([(X0, Y0, z + 2), (X1, Y0, z + 2), (X1, Y1, z + 2), (X0, Y1, z + 2)], lambda u, v, x, y: "w" if (x + y) % 5 == 0 else "h" if dith(x, y, .5) else "H")
        z += 3
    return p.done([(0, 0)])


def p_counter():
    """계산대: 널판 앞막이와 두툼한 윗널, 위에 저울판과 작은 상자. X 방향 2칸"""
    p = Prop(76, 44, 22, 26)
    X0, X1, Y0, Y1, H = .05, 1.95, .3, .8, 14
    box(p, X0, X1, Y0, Y1, 0, H, lambda u, v, x, y: "B" if x % 5 == 0 or v > .85 else "b" if dith(x, y, .7) else "s", lambda u, v, x, y: "B")
    p.face([(X0 - .03, Y0 - .03, H), (X1 + .03, Y0 - .03, H), (X1 + .03, Y1 + .03, H), (X0 - .03, Y1 + .03, H)], lambda u, v, x, y: "s" if dith(x, y, .7) else "h")
    box(p, 1.4, 1.7, .4, .7, H, H + 4, lambda u, v, x, y: "B" if v < .3 else "b", lambda u, v, x, y: "K")
    p.face([(1.4, .4, H + 4), (1.7, .4, H + 4), (1.7, .7, H + 4), (1.4, .7, H + 4)], lambda u, v, x, y: "b")
    x, y = p.P(.5, .55, H)
    for dx in range(-4, 5): p.dot(x + dx, y - 1, "H"); p.dot(x + dx, y - 5, "h" if dx < 2 else "H")
    p.dot(x, y - 2, "K"); p.dot(x, y - 3, "K"); p.dot(x, y - 4, "K")
    return p.done([(0, 0), (1, 0)])


def tent_wall(axis):
    """군막 벽 한 칸: 나무 기둥과 도리에 맨 짐승 가죽 천. 칸마다 기둥 하나, 위에 붉은 술을 두른다. 잇대어 쓴다"""
    p = Prop(48, 84, 24, 68)
    lit = axis == "x"
    H = 50
    def hide(u, v, x, y):
        if v > .9: return ("r" if lit else "R") if (x // 3) % 2 else "R"  # 위에 두른 붉은 술
        sag = math.sin(u * math.pi)  # 기둥 사이에서 늘어진 정도
        if v > .86 - .1 * sag: return "B" if v > .84 - .1 * sag else "K"  # 처진 윗자락 뒤의 어둠
        if v < .07: return "B" if (x // 2) % 5 else "s"  # 말뚝에 맨 밑단
        seam = v - .46 + .1 * sag  # 가죽을 이은 솔기: 아래로 처진 곡선과 바늘땀
        if abs(seam) < .016: return "B"
        if .016 <= seam < .05 and x % 4 == 0: return "B"
        t = v + .1 * sag + .05 * math.sin(u * 4 * math.pi)  # 처진 결을 따라 위가 밝다
        if lit:
            if t > .72: return "s" if dith(x, y, .5) else "b"
            return "s" if t > .3 or dith(x, y, .6) else "b"
        return "b" if t > .3 or dith(x, y, .6) else "B"
    def wood(u, v, x, y): return ("b" if u < .5 else "B") if lit else ("B" if u < .5 else "K")
    def quad(a, b, z0, z1, tex):
        a, b = run(axis, a, .5), run(axis, b, .5)
        p.face([(*a, z0), (*b, z0), (*b, z1), (*a, z1)], tex, ((*a, z0), (*b, z0), (*a, z1)))
    quad(0, 1, 0, H, hide)
    quad(0, 1, H, H + 3, lambda u, v, x, y: "b" if v > .5 else "B")  # 도리
    quad(0, .12, 0, H + 7, wood)  # 기둥
    return p.done([(0, 0)])


def camp_wall(axis, lit_trim, dark_trim):
    """막사 안의 삼베 벽 한 칸: 명도 두 단계의 거친 세로 줄무늬, 위에 나라 색 띠와 늘어뜨린 세모 자락, 밑단에 같은 색 선.
    칸마다 가는 기둥 하나. 높이는 궁의 장막과 같다. 잇대어 쓴다"""
    p = Prop(48, 84, 24, 68)
    lit = axis == "x"
    H = 58
    def cloth(u, v, x, y):
        hung = v - (.86 - .14 * max(0, 1 - abs((u * 2) % 1 - .5) * 2))  # 세모 자락의 아랫선. 반 칸마다 하나
        if v > .95: return dark_trim
        if v > .86: return lit_trim if lit else dark_trim
        if hung > .025: return lit_trim if (u * 2) % 1 < .5 else dark_trim  # 자락: 왼쪽 반이 밝다
        if hung > 0: return "B"
        if .09 < v < .13: return dark_trim  # 밑단 선
        if v <= .09: return "B" if lit else "K"
        stripe = int(u * 4) % 2  # 4px 줄: 이웃 칸과 이어진다
        a, b = (("w", "h") if stripe else ("h", "s")) if lit else (("h", "H") if stripe else ("H", "H"))
        weave = (x + y * 2) % 5 == 0 or y % 6 == 0 and x % 2  # 성긴 올
        return b if weave else a
    def quad(a, b, z0, z1, tex):
        a, b = run(axis, a, .5), run(axis, b, .5)
        p.face([(*a, z0), (*b, z0), (*b, z1), (*a, z1)], tex, ((*a, z0), (*b, z0), (*a, z1)))
    quad(0, 1, 0, H, cloth)
    quad(0, 1, H, H + 3, lambda u, v, x, y: "b" if v > .5 else "B")  # 도리
    quad(0, .09, 0, H + 6, lambda u, v, x, y: ("b" if u < .5 else "B") if lit else ("B" if u < .5 else "K"))  # 기둥
    return p.done([(0, 0)])


def p_tent_inside_wall_l(): return camp_wall("y", "y", "b")  # 백제: 노랑·갈색
def p_tent_inside_wall_r(): return camp_wall("x", "y", "b")
def p_tent_inside_wall_red_l(): return camp_wall("y", "r", "R")  # 고구려: 빨강·짙은 빨강
def p_tent_inside_wall_red_r(): return camp_wall("x", "r", "R")


def p_chair():
    """의자: 등받이와 팔걸이가 있는 나무 의자. 앞(앉는 쪽)은 화면 왼쪽 아래(dl). 1칸. 같은 칸의 앉은 조형이 앞에 그려진다"""
    p = Prop(40, 56, 20, 36)
    X0, X1, Y0, Y1, H = .2, .8, .22, .8, 7
    front = lambda u, v, x, y: "b"
    side = lambda u, v, x, y: "B"
    def leg(X, Y, top): box(p, X, X + .09, Y, Y + .09, 0, top, front, side)
    leg(X0, Y0, 26); leg(X1 - .09, Y0, 26)  # 뒷다리는 등받이 기둥까지 올라간다
    rail = lambda u, v, x, y: "y" if v > .8 else "s" if v > .45 else "b"
    p.face([(X0, Y0 + .05, 21), (X1, Y0 + .05, 21), (X1, Y0 + .05, 26), (X0, Y0 + .05, 26)], rail,
           ((X0, Y0 + .05, 21), (X1, Y0 + .05, 21), (X0, Y0 + .05, 26)))  # 윗가로대
    p.face([(.31, Y0 + .05, H), (.69, Y0 + .05, H), (.69, Y0 + .05, 21), (.31, Y0 + .05, 21)],
           lambda u, v, x, y: "s" if u < .35 else "b" if u < .75 else "B", ((.31, Y0 + .05, H), (.69, Y0 + .05, H), (.31, Y0 + .05, 21)))  # 등판 널
    leg(X0, Y1 - .09, H); leg(X1 - .09, Y1 - .09, H)
    box(p, X0, X1, Y0, Y1, H - 3, H, lambda u, v, x, y: "b" if v > .4 else "B", side)
    p.face([(X0, Y0, H), (X1, Y0, H), (X1, Y1, H), (X0, Y1, H)], lambda u, v, x, y: "b" if u < .12 or u > .88 or v > .9 else "w" if dith(x, y, .2) else "h")  # 앉는 널에 깐 털가죽
    for X in (X0, X1 - .09):  # 팔걸이와 받침
        leg(X, Y1 - .17, H + 7)
        p.line((X + .04, Y0 + .05, H + 8), (X + .04, Y1 - .12, H + 8), "s")
    return p.done([(0, 0)])


def p_tent_wall_l(): return tent_wall("y")  # 화면 왼쪽 위 벽(Y 방향으로 잇는다)
def p_tent_wall_r(): return tent_wall("x")  # 화면 오른쪽 위 벽(X 방향으로 잇는다)


def p_banner_stand_red():
    """붉은 깃발 세움대: 열십자 나무 받침에 세운 장대와 늘어뜨린 붉은 깃(고구려). 끝이 두 갈래. 1칸"""
    p = Prop(36, 84, 14, 70)
    for x0, x1, y0, y1 in ((.42, .58, .15, .85), (.15, .85, .42, .58)):
        box(p, x0, x1, y0, y1, 0, 3, lambda u, v, x, y: "b", lambda u, v, x, y: "B")
        p.face([(x0, y0, 3), (x1, y0, 3), (x1, y1, 3), (x0, y1, 3)], lambda u, v, x, y: "s" if dith(x, y, .4) else "b")
    cx, cy = p.Pi(.5, .5)
    for y in range(cy - 60, cy - 2): p.dot(cx, y, "b"); p.dot(cx + 1, y, "B")
    for dx, c in ((0, "w"), (1, "h")): p.dot(cx + dx, cy - 61, "y"); p.dot(cx + dx, cy - 62, c)
    for dx in range(0, 13): p.dot(cx + dx, cy - 57, "B")
    for dy in range(0, 30):
        for dx in range(2, 13):
            if dy > 25 and 5 < dx < 9: continue  # 두 갈래 끝
            fold = (dx + dy // 7) % 5
            c = "y" if dy == 1 else "r" if fold < 2 else "R"
            if dx == 12 or dy == 29: c = "R"
            if 8 < dy < 17 and 4 < dx < 10 and abs(dx - 7) + abs(dy - 12.5) < 4: c = "K"  # 가운데의 검은 표
            p.dot(cx + dx, cy - 56 + dy, c)
    return p.done([(0, 0)])


def p_brazier():
    """화로: 세 발 달린 무쇠 그릇에 숯불. 1칸"""
    p = Prop(32, 48, 16, 34)
    cx, cy = p.Pi(.5, .5)
    for x0, x1, y1 in ((-6, -8, 2), (6, 8, 2), (0, 0, 4)):  # 발
        for i in range(10):
            x = round(cx + x0 + (x1 - x0) * i / 9); y = cy - 9 + round((y1 + 9) * i / 9)
            p.dot(x, y, "H"); p.dot(x + 1, y, "K")
    for dy in range(0, 8):  # 그릇
        r = [10, 10, 10, 9, 8, 7, 6, 4][dy]
        for dx in range(-r, r + 1): p.dot(cx + dx, cy - 14 + dy, "h" if dx < -r + 3 and dy < 5 else "H" if dx < 2 else "K")
    for dy in range(-3, 4):  # 아가리와 숯불
        for dx in range(-10, 11):
            d = (dx / 10.5) ** 2 + (dy / 3.5) ** 2
            if d <= 1: p.dot(cx + dx, cy - 14 + dy, ("h" if dx < 0 else "H") if d > .62 else "y" if (dx * 5 + dy * 3) % 7 == 0 else "r" if (dx + dy) % 2 else "R")
    for x, h in ((-4, 6), (0, 11), (4, 7)):  # 불꽃 셋
        for i in range(h):
            r = 2 if i < h * .5 else 1 if i < h * .8 else 0
            for dx in range(-r, r + 1): p.dot(cx + x + dx, cy - 15 - i, "w" if dx == 0 and i < 2 else "y" if abs(dx) < r or i < h * .4 else "r")
    return p.done([(0, 0)])


def p_map_table():
    """지도 탁자: 막사 가운데의 큰 널 탁자에 편 가죽 지도. 먹으로 그린 산줄기와 길, 푸른 강과 해안, 붉은 말과 노란 말.
    글자는 없다. 긴 쪽은 Y 방향(안쪽에서 입구 쪽). 2×3칸"""
    p = Prop(96, 72, 56, 24)
    X0, X1, Y0, Y1, H = .1, 1.9, .1, 2.9, 11
    for X, Y in ((X0 + .05, Y1 - .2), (X1 - .2, Y1 - .2), (X1 - .2, Y0 + .05), (X1 - .2, 1.42)):  # 다리
        box(p, X, X + .15, Y, Y + .15, 0, H - 3, lambda u, v, x, y: "b", lambda u, v, x, y: "B")
    box(p, X0, X1, Y0, Y1, H - 3, H, lambda u, v, x, y: "b" if v > .4 else "B", lambda u, v, x, y: "B")
    p.face([(X0, Y0, H), (X1, Y0, H), (X1, Y1, H), (X0, Y1, H)], lambda u, v, x, y: "s" if dith(x, y, .5) else "b")
    p.face([(.3, .3, H), (1.7, .3, H), (1.7, 2.7, H), (.3, 2.7, H)],
           lambda u, v, x, y: "s" if u < .04 or u > .96 or v < .025 or v > .975 else "h" if dith(x, y, .15) else "w",
           ((.3, .3, H), (1.7, .3, H), (.3, 2.7, H)))
    def path(pts, c):
        for a, b in zip(pts, pts[1:]): p.line((*a, H), (*b, H), c)
    path([(.36, .9), (.6, 1.1), (.55, 1.45), (.9, 1.7), (1.2, 1.65), (1.64, 1.95)], "c")  # 강
    path([(.36, 2.25), (.6, 2.35), (.65, 2.6)], "n")  # 해안
    for X, Y in ((.55, .6), (.8, .5), (1.05, .65), (1.4, .85), (1.45, 1.25)):  # 산: 작은 꺾은 선
        x, y = p.Pi(X, Y, H)
        for dx, dy in ((-2, 0), (-1, -1), (0, -2), (1, -1), (2, 0)): p.dot(x + dx, y + dy, "H")
    for k in range(13):  # 길: 점선
        t = k / 12; x, y = p.Pi(1.3 - .45 * t, .45 + 2.05 * t, H); p.dot(x, y, "B"); p.dot(x - 1, y, "B")
    for X, Y, c, d in ((.75, .9, "r", "R"), (1.15, 1.05, "r", "R"), (.8, 2.15, "y", "b"), (1.3, 2.25, "y", "b")):  # 말
        x, y = p.Pi(X, Y, H)
        for dy, col in ((0, "K"), (1, d), (2, c), (3, c)): p.dot(x, y - dy, col); p.dot(x + 1, y - dy, d)
    return p.done([(x, y) for y in range(3) for x in range(2)])


PROPS = {
    # 군막 안
    "tent_wall_l": p_tent_wall_l, "tent_wall_r": p_tent_wall_r, "banner_stand_red": p_banner_stand_red,
    "brazier": p_brazier, "map_table": p_map_table, "chair": p_chair,
    "tent_inside_wall_l": p_tent_inside_wall_l, "tent_inside_wall_r": p_tent_inside_wall_r,
    "tent_inside_wall_red_l": p_tent_inside_wall_red_l, "tent_inside_wall_red_r": p_tent_inside_wall_red_r,
    # 궁 안
    "pillar": p_pillar, "dais": p_dais, "daebed": p_daebed, "curtain": p_curtain, "curtain_y": p_curtain_y,
    "screen": p_screen, "lamp": p_lamp, "banner": p_banner,
    # 마을
    "choga": p_choga, "pit_house": p_pit_house, "office": p_office, "earth_wall": p_earth_wall, "earth_wall_y": p_earth_wall_y,
    "earth_wall_corner": p_earth_wall_corner, "mud_wall": p_mud_wall, "mud_wall_y": p_mud_wall_y, "gate": p_gate, "fence": p_fence, "fence_y": p_fence_y, "well": p_well,
    "jar": p_jar, "jar_sunk": p_jar_sunk, "jars_row": p_jars_row, "tree": p_tree, "pine": p_pine,
    # 상점
    "shop_front": p_shop_front, "shelf": p_shelf, "chest": p_chest, "cloth": p_cloth, "iron_bars": p_iron_bars, "counter": p_counter,
    # 진영
    "tent": p_tent, "stockade": p_stockade, "stockade_y": p_stockade_y,
}


def prop(kind):
    """(그림, 발자국, 기준점): 기준점은 칸 (0, 0) 중심이 놓이는 그림 안의 픽셀. 그림은 내용에 맞게 잘라 낸다"""
    global CLIP
    CLIP = None
    im, fp, (ax, ay) = PROPS[kind]()
    im = rim(im) if kind not in SEAM else seamless(im, rim(im), SEAM[kind], ax, ay - 8)
    b = im.getbbox()
    assert b[0] > 0 and b[1] > 0 and b[2] < im.width and b[3] < im.height, (kind, b, im.size)  # 그림판에 잘리지 않았다
    return im.crop(b), fp, (ax - b[0], ay - b[1])


# 이음 조각: 앞 조각의 끝면을 덮는 쪽(X=0 또는 Y=0 면)에는 테두리를 두지 않아 이은 자리에 금이 가지 않는다
SEAM = {"earth_wall": "x", "earth_wall_y": "y", "mud_wall": "x", "mud_wall_y": "y", "curtain": "x", "curtain_y": "y", "tent_wall_r": "x", "tent_wall_l": "y",
        "tent_inside_wall_r": "x", "tent_inside_wall_l": "y", "tent_inside_wall_red_r": "x", "tent_inside_wall_red_l": "y"}


def seamless(raw, rimmed, axis, ox, oy):
    """raw에 없던 테두리 픽셀 가운데 이음 면(칸 공간 X=0 또는 Y=0, 높이 0..72)의 화면 자리에 든 것을 지운다"""
    out = rimmed.copy(); q = out.load(); r = raw.load()
    for y in range(out.height):
        for x in range(out.width):
            if q[x, y][3] and not r[x, y][3]:
                t = (ox - x + .5) / 16 if axis == "x" else (x + .5 - ox) / 16  # 이음 면 위의 Y(또는 X)
                if -.1 <= t <= 1.1 and -1 <= oy + t * 8 - y <= 72: q[x, y] = (0, 0, 0, 0)
    return out


def parts(kind):
    """칸마다의 조각 [(칸, 그림, 기준점)]: 기준점은 그 칸 중심이 놓이는 픽셀. 각 픽셀은 그 픽셀을 덮는 칸 가운데
    가장 앞(Iso.depth, 같으면 x가 큰 쪽)인 칸에 준다. 그래서 조각을 그 순서로 겹치면 prop()의 그림과 같다"""
    global CLIP
    full, fp, (ax, ay) = prop(kind)
    if len(fp) == 1: return [(fp[0], full, (ax, ay))]
    CLIP = None; b0 = rim(PROPS[kind]()[0]).getbbox()  # 여러 칸 소품은 이음 조각이 아니다
    owner = {}
    order = sorted(fp, key=lambda c: (c[0] + c[1], c[0]))
    for c in order:
        cx, cy = c
        CLIP = (cx if (cx - 1, cy) in fp else -math.inf, cx + 1 if (cx + 1, cy) in fp else math.inf,
                cy if (cx, cy - 1) in fp else -math.inf, cy + 1 if (cx, cy + 1) in fp else math.inf)
        im = PROPS[kind]()[0].crop(b0); px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                if px[x, y][3]: owner[x, y] = c  # 뒤 칸부터 차례로 덮으니 마지막이 가장 앞 칸이다
    CLIP = None
    fx = full.load(); todo = [(x, y) for y in range(full.height) for x in range(full.width) if fx[x, y][3] and (x, y) not in owner]
    for q in list(owner):
        if not fx[q][3]: del owner[q]
    while todo:  # 테두리와 화면 좌표 점: 이웃 픽셀의 조각을 따른다
        left = []
        for x, y in todo:
            near = [owner[q] for q in ((x - 1, y), (x, y - 1), (x + 1, y), (x, y + 1)) if q in owner]
            if near: owner[x, y] = max(near, key=lambda c: (c[0] + c[1], c[0]))
            else: left.append((x, y))
        assert len(left) < len(todo), kind
        todo = left
    out = []
    for c in order:
        im = Image.new("RGBA", full.size); px = im.load()
        for (x, y), o in owner.items():
            if o == c: px[x, y] = fx[x, y]
        cx, cy = ax + (c[0] - c[1]) * 16, ay + (c[0] + c[1]) * 8
        b = im.getbbox() or (cx, cy, cx + 1, cy + 1)  # 앞 칸에 다 가려진 뒤 칸은 빈 한 픽셀 조각
        out.append((c, im.crop(b), (cx - b[0], cy - b[1])))
    return out


TILES = ["dirt", "yard", "grass", "field", "wood", "mat", "tent", "tent_inside"]
WALK = {"dirt", "yard", "wood", "mat", "tent", "tent_inside"}
# 이웃 칸 방향 → 그 쪽 가장자리를 찾는 마름모 안의 걸음. 이름은 이웃이 놓인 화면 쪽
EDGES = {"edge_ul": ((-1, 0), (-2, -1)), "edge_ur": ((0, -1), (2, -1)), "edge_dr": ((1, 0), (2, 1)), "edge_dl": ((0, 1), (-2, 1))}


def tile_sheet():
    """타일 한 줄(32×16 칸): 바닥 여덟과 가장자리 덧그림 넷. 반환: (그림, 이름 → 칸 번호)"""
    ims = [tile(k) for k in TILES] + [edge(st) for _, st in EDGES.values()]
    sheet = Image.new("RGBA", (TW * len(ims), TH))
    for i, im in enumerate(ims): sheet.alpha_composite(im, (i * TW, 0))
    return sheet, {n: i for i, n in enumerate(TILES + list(EDGES))}


def paste(dst, src, x, y):
    """그림 밖으로 나가는 부분은 잘라 내고 겹친다"""
    l, t = max(0, -x), max(0, -y)
    if l < src.width and t < src.height: dst.alpha_composite(src, (x + l, y + t), (l, t))


def compose(floor, props, people, margin=56):
    """확인용 장면: floor는 글자 줄(d 흙길, y 마당, g 풀숲, f 밭, w 마루, m 돗자리, t 군막 가죽, i 막사 안), props는 (이름, gx, gy),
    people은 (그림, gx, gy). 게임처럼 칸 조각과 인물을 Iso.depth(같으면 x) 순서로 그린다"""
    keys = {"d": "dirt", "y": "yard", "g": "grass", "f": "field", "w": "wood", "m": "mat", "t": "tent", "i": "tent_inside"}
    NY, NX = len(floor), len(floor[0]); ox, oy = NY * 16, margin
    im = Image.new("RGBA", ((NX + NY) * 16, (NX + NY) * 8 + oy + 4))
    tiles = {k: tile(k) for k in TILES}; edges = {n: edge(st) for n, (_, st) in EDGES.items()}
    walk = lambda x, y: 0 <= x < NX and 0 <= y < NY and keys[floor[y][x]] in WALK
    for gy in range(NY):
        for gx in range(NX):
            at = (ox + (gx - gy) * 16 - 16, oy + (gx + gy) * 8)
            paste(im, tiles[keys[floor[gy][gx]]], *at)
            if walk(gx, gy):
                for n, ((dx, dy), _) in EDGES.items():
                    if not walk(gx + dx, gy + dy): paste(im, edges[n], *at)
    objs = []
    for kind, gx, gy in props:
        for (cx, cy), img, anc in parts(kind): objs.append((gx + cx, gy + cy, img, anc))
    objs += [(gx, gy, img, (12, 29)) for img, gx, gy in people]
    for gx, gy, img, (ax, ay) in sorted(objs, key=lambda o: (o[0] + o[1], o[0])):
        paste(im, img, ox + (gx - gy) * 16 - ax, oy + (gx + gy) * 8 + 8 - ay)
    return im
