# 쿼터뷰 바닥 타일(32×16 마름모)과 소품. 한 칸 이웃 중심 사이는 (16, 8)px.
# 칸 (gx, gy)의 중심은 화면 ((gx - gy) * 16, (gx + gy) * 8 + 8)이다(원점은 칸 (0, 0) 마름모의 위 꼭짓점).
# 고증: 흙을 다져 쌓은 토성, 초가와 반움집이 대부분, 기와는 관청 한 채에만, 처마는 거의 곧게. 장독대와 솟대는 쓰지 않는다.
import math
import random

from PIL import Image, ImageDraw

from kit import rim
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


def tile(kind):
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
            elif kind == "path":  # 흙길: 밟혀 다져진 갈색 흙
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
    elif kind == "path":  # 자갈과 바퀴 자국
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


class Prop:
    """칸 좌표 (X, Y)와 높이 Z(px)로 면을 그린다. 칸 공간 (0, 0, 0)이 그림의 (ox, oy)다"""

    def __init__(s, w, h, ox, oy):
        s.im = Image.new("RGBA", (w, h)); s.px = s.im.load(); s.ox, s.oy = ox, oy

    def P(s, X, Y, Z=0): return (s.ox + (X - Y) * 16, s.oy + (X + Y) * 8 - Z)

    def face(s, pts, tex, basis=None):
        """칸 공간 다각형을 채운다. tex(u, v, x, y)는 색 글자(None이면 비움). u, v는 basis(A, B, C)의 AB, AC 방향 좌표"""
        scr = [s.P(*p) for p in pts]
        A, B, C = [s.P(*p) for p in (basis or pts[:3])]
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
        ImageDraw.Draw(s.im).line((s.P(*p), s.P(*q)), fill=MIX[c] + (255,))

    def dot(s, x, y, c):
        if 0 <= x < s.im.width and 0 <= y < s.im.height: s.px[int(x), int(y)] = MIX[c] + (255,)

    def done(s, footprint):
        return rim(s.im), footprint, (s.ox, s.oy + 8)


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


def prop(kind):
    return PROPS[kind]()


def p_thatch():
    """초가: 흙벽에 나무 기둥, 두툼한 이엉 지붕. 2×2칸"""
    p = Prop(88, 92, 44, 46)
    a, b, h = .25, 1.75, 22
    p.face([(a, b, 0), (b, b, 0), (b, b, h), (a, b, h)], earth_wall(True), ((a, b, 0), (b, b, 0), (a, b, h)))
    p.face([(b, a, 0), (b, b, 0), (b, b, h), (b, a, h)], earth_wall(False), ((b, b, 0), (b, a, 0), (b, b, h)))
    for X in (a, 1, b):  # 기둥
        p.line((X, b, 0), (X, b, h), "B")
    for Y in (a, 1):
        p.line((b, Y, 0), (b, Y, h), "K")
    # 문: 왼쪽 벽 가운데, 널문과 문틀
    p.face([(.7, b, 0), (1.2, b, 0), (1.2, b, 16), (.7, b, 16)], lambda u, v, x, y: "B" if x % 3 == 0 else "b", ((.7, b, 0), (1.2, b, 0), (.7, b, 16)))
    p.line((.7, b, 16), (1.2, b, 16), "B")
    # 오른쪽 벽의 작은 살창
    p.face([(b, .7, 10), (b, 1.1, 10), (b, 1.1, 16), (b, .7, 16)], lambda u, v, x, y: "K" if x % 2 else "B", ((b, 1.1, 10), (b, .7, 10), (b, 1.1, 16)))
    L, D = "yss", "sbB"
    R0, R1, E01, E11, E10 = roof_hip(p, -.15, -.15, 2.15, 2.15, h + 2, 26, thatch(L, D), thatch(D, "bBB"), .36, 4)
    p.line(R0, R1, "b")
    return p.done([(0, 0), (1, 0), (0, 1), (1, 1)])


def p_pit():
    """반움집: 땅을 파고 지붕이 땅에 닿는 집. 둘레의 흙 둑과 앞쪽 출입구. 2×2칸"""
    p = Prop(80, 68, 40, 32)
    p.face([(-.05, 2.05, 0), (2.05, 2.05, 0), (2.05, 2.05, 3), (-.05, 2.05, 3)], earth_wall(True), ((-.05, 2.05, 0), (2.05, 2.05, 0), (-.05, 2.05, 3)))
    p.face([(2.05, -.05, 0), (2.05, 2.05, 0), (2.05, 2.05, 3), (2.05, -.05, 3)], earth_wall(False), ((2.05, 2.05, 0), (2.05, -.05, 0), (2.05, 2.05, 3)))
    roof_hip(p, 0, 0, 2, 2, 3, 32, thatch("sbb", "bBB"), thatch("bBB", "BBK"), .5)
    # 꼭대기의 연기 구멍 덮개
    p.face([(.85, 1, 35), (1.15, 1, 35), (1.15, 1, 39), (.85, 1, 39)], lambda u, v, x, y: "B" if v < .5 else "b", ((.85, 1, 35), (1.15, 1, 35), (.85, 1, 39)))
    # 출입구: 앞쪽 지붕에 낸 작은 맞배 덧지붕과 어두운 구멍
    p.face([(.7, 2.35, 0), (1.3, 2.35, 0), (1.3, 2.35, 7), (1, 2.35, 11), (.7, 2.35, 7)], lambda u, v, x, y: "K" if .15 < u < .85 and v < .55 else "b", ((.7, 2.35, 0), (1.3, 2.35, 0), (.7, 2.35, 7)))
    p.face([(.6, 1.7, 9), (1, 1.7, 14), (1, 2.45, 12), (.6, 2.45, 7)], thatch("ssb", "bBB"), ((.6, 2.45, 7), (.6, 1.7, 9), (1, 2.45, 12)))
    p.face([(1, 1.7, 14), (1.4, 1.7, 9), (1.4, 2.45, 7), (1, 2.45, 12)], thatch("bBB", "BBK"), ((1.4, 2.45, 7), (1.4, 1.7, 9), (1, 2.45, 12)))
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


def p_wall():
    """토성 한 토막: 흙을 켜켜이 다져 쌓은(판축) 사다리꼴 둑. 위에 풀이 덮였다. X 방향 4칸"""
    p = Prop(116, 78, 20, 40)
    L, base, top, h = 4, (0, 1), (.3, .7), 32
    def layers(lit):
        def tex(u, v, x, y):
            z = v * h; k = int(z) // 2  # 두 픽셀마다 한 켜. 켜 사이 금은 드문드문 끊긴다
            if int(z) % 2 == 0 and hsh(k, x // 5) > .45: return "B" if lit else "K"
            c = ("s" if k % 3 else "b") if lit else ("b" if k % 3 else "B")
            return c if dith(x, y, .85) else "b" if lit else "B"
        return tex
    # 앞(왼쪽 아래를 보는) 비탈면, 오른쪽 끝 단면, 윗면의 풀
    p.face([(0, base[1], 0), (L, base[1], 0), (L, top[1], h), (0, top[1], h)], layers(True), ((0, base[1], 0), (L, base[1], 0), (0, top[1], h)))
    p.face([(L, base[1], 0), (L, base[0], 0), (L, top[0], h), (L, top[1], h)], layers(False), ((L, base[1], 0), (L, base[0], 0), (L, top[1], h)))
    p.face([(0, top[0], h), (L, top[0], h), (L, top[1], h), (0, top[1], h)], lambda u, v, x, y: "l" if dith(x, y, .3) else "g")
    for i in range(14):  # 비탈에 붙은 풀포기
        X = .15 + i * .28; x, y = p.P(X, .95, 3 + (i * 7) % 18)
        p.dot(x, y, "G"); p.dot(x + 1, y - 1, "g"); p.dot(x - 1, y - 1, "G")
    for i in range(20):
        x, y = p.P(.1 + i * .2, .5, h); p.dot(x, y - 1, "G"); p.dot(x + 1, y - 2, "g")
    return p.done([(i, 0) for i in range(L)])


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


def p_jar():
    """큰 독: 붉은 갈색 흙으로 구운 독. 넓은 어깨에 두른 금, 두툼한 아가리, 왼쪽 위의 빛. 1칸"""
    im = Image.new("RGBA", (20, 24)); px = im.load(); cx = 9.5
    for y in range(4, 22):
        t = (y - 4) / 18; r = 3 + 5.5 * math.sin(min(1, t * 1.15) * math.pi * .8 + .35)
        for x in range(20):
            dx = x - cx
            if abs(dx) <= r:
                sh = dx / max(r, 1) + (y - 9) / 22
                c = "w" if sh < -.62 and 6 < y < 12 else "s" if sh < -.3 else "b" if sh < .45 else "B"
                if c == "s" and dith(x, y, .35): c = "b"
                if y == 9 and c != "w": c = "B" if c != "B" else "K"  # 어깨의 두른 금
                px[x, y] = MIX[c] + (255,)
    for x in range(5, 15): px[x, 3] = MIX["B" if x in (5, 14) else "s" if x < 9 else "b"] + (255,)  # 아가리 테
    for x in range(6, 14): px[x, 2] = MIX["b" if x < 10 else "B"] + (255,)
    for x in range(7, 13): px[x, 3] = MIX["K"] + (255,)  # 아가리 속
    for x in range(5, 15): px[x, 22] = MIX["K"] + (255,)
    return rim(im), [(0, 0)], (10, 19)


def p_fence():
    """나무 울타리: 말뚝과 가로대 두 줄. 걸을 수 없는 풀숲과 마당을 가른다. X 방향 2칸"""
    p = Prop(68, 40, 18, 22)
    y = .5
    for i in range(9):
        X = .05 + i * .235
        p.face([(X, y, 0), (X + .07, y, 0), (X + .07, y, 13), (X, y, 13)], lambda u, v, x, yy: "s" if u < .5 else "b")
        x0, y0 = p.P(X, y, 13); p.dot(x0, y0, "w")
    for z in (4, 9):
        p.face([(0, y + .02, z), (2, y + .02, z), (2, y + .02, z + 2), (0, y + .02, z + 2)], lambda u, v, x, yy: "b" if v > .5 else "B")
    return p.done([(0, 0), (1, 0)])


def p_well():
    """우물: 통나무를 井자로 짠 틀, 안의 검은 물, 옆에 두레박. 1칸"""
    p = Prop(40, 32, 20, 14)
    h = 8
    log = lambda lit: (lambda u, v, x, y: "B" if int(v * h) % 4 == 3 else ("s" if lit else "b") if dith(x, y, .55) else ("b" if lit else "B"))
    # 뒤쪽 두 통나무 안쪽 면, 물, 앞쪽 두 통나무
    p.face([(.1, .3, 0), (.9, .3, 0), (.9, .3, h), (.1, .3, h)], log(False), ((.1, .3, 0), (.9, .3, 0), (.1, .3, h)))
    p.face([(.3, .1, 0), (.3, .9, 0), (.3, .9, h), (.3, .1, h)], log(True), ((.3, .9, 0), (.3, .1, 0), (.3, .9, h)))
    p.face([(.3, .3, h - 1), (.75, .3, h - 1), (.75, .75, h - 1), (.3, .75, h - 1)], lambda u, v, x, y: "n" if (x + 2 * y) % 7 == 0 else "N")
    for pts in ([(.3, .05, h), (.3, .95, h), (.1, .95, h), (.1, .05, h)], [(.05, .1, h), (.95, .1, h), (.95, .3, h), (.05, .3, h)],
                [(.75, .05, h), (.95, .05, h), (.95, .95, h), (.75, .95, h)], [(.05, .75, h), (.95, .75, h), (.95, .95, h), (.05, .95, h)]):
        p.face(pts, lambda u, v, x, y: "s" if dith(x, y, .5) else "b")  # 통나무 윗면
    p.face([(.05, .95, 0), (.95, .95, 0), (.95, .95, h), (.05, .95, h)], log(True), ((.05, .95, 0), (.95, .95, 0), (.05, .95, h)))
    p.face([(.95, .05, 0), (.95, .95, 0), (.95, .95, h), (.95, .05, h)], log(False), ((.95, .95, 0), (.95, .05, 0), (.95, .95, h)))
    for X, Y in ((.05, .95), (.95, .95), (.95, .05)):  # 井자로 튀어나온 통나무 끝
        x, y = p.P(X, Y, h); p.dot(x, y - 1, "w"); p.dot(x, y, "b")
    # 두레박과 줄
    x, y = p.P(1.2, .55, 0)
    for dy in range(5):
        for dx in range(-2, 3): p.dot(x + dx, y - dy, "B" if dx == 2 or dy == 0 or dy == 4 else "b" if dx < 1 else "s")
    p.dot(x - 1, y - 5, "B"); p.dot(x - 1, y - 6, "B"); p.dot(x, y - 7, "B")
    return p.done([(0, 0)])


PROPS = {"thatch": p_thatch, "pit": p_pit, "office": p_office, "wall": p_wall, "gate": p_gate, "jar": p_jar, "well": p_well, "fence": p_fence}


# 이웃 칸 방향 → 마름모 안에서 그 쪽 가장자리를 찾는 걸음
SIDES = {(-1, 0): (-2, -1), (0, -1): (2, -1), (1, 0): (2, 1), (0, 1): (-2, 1)}


def edged(t, steps):
    """걸을 수 있는 칸이 풀숲과 닿는 가장자리에 짙은 흙 테와 풀이 덮인 자국을 넣는다. 걷는 땅이 닫힌 모양으로 읽힌다"""
    t = t.copy(); px = t.load()
    for y in range(TH):
        for x in range(TW):
            if not inside(x, y): continue
            for a, b in steps:
                if not inside(x + a, y + b):
                    px[x, y] = MIX["B"] + (255,)
                elif not inside(x + 2 * a, y + 2 * b) and (x * 3 + y) % 4 == 0:
                    px[x, y] = MIX["G"] + (255,)
    return t


def corner(king):
    """시안용 마을 한 구석: 토성과 성문 앞 흙길, 관청 마당, 초가와 반움집, 독, 우물"""
    NX, NY = 11, 10
    ground = [["grass"] * NX for _ in range(NY)]
    for gy in range(1, NY): ground[gy][4] = ground[gy][5] = "path"
    for gx, gy in [(x, y) for x in range(0, 4) for y in range(1, 5)] + [(x, y) for x in range(6, 10) for y in range(1, 5)] + \
            [(x, y) for x in range(1, 4) for y in range(6, 9)] + [(6, y) for y in range(6, 9)] + [(x, 8) for x in range(7, 10)] + [(9, 6), (9, 7)]:
        ground[gy][gx] = "yard"
    ox, oy = NY * 16, 56
    W, H = (NX + NY) * 16, (NX + NY) * 8 + oy + 4
    im = Image.new("RGBA", (W, H))
    tiles = {k: tile(k) for k in ("grass", "path", "yard")}
    walk = lambda gx, gy: 0 <= gx < NX and 0 <= gy < NY and ground[gy][gx] != "grass"
    for gy in range(NY):
        for gx in range(NX):
            t = tiles[ground[gy][gx]]
            if walk(gx, gy): t = edged(t, [st for (dx, dy), st in SIDES.items() if not walk(gx + dx, gy + dy)])
            paste(im, t, ox + (gx - gy) * 16 - 16, oy + (gx + gy) * 8)
    items = [("wall", 0, 0), ("gate", 4, 0), ("wall", 6, 0), ("office", 0, 2), ("thatch", 7, 2), ("pit", 7, 6),
             ("jar", 6, 3), ("jar", 9, 4), ("jar", 6, 4), ("well", 2, 7), ("fence", 6, 5), ("fence", 8, 5), ("fence", 0, 5)]
    objs = []
    for kind, gx, gy in items:
        img, fp, anc = prop(kind)
        objs.append((max(gx + x + gy + y for x, y in fp), gx, img, gx, gy, anc))
    objs.append((4 + 6, 4, king, 4, 6, (12, 29)))
    for _, _, img, gx, gy, (ax, ay) in sorted(objs, key=lambda o: o[:2]):
        paste(im, img, ox + (gx - gy) * 16 - ax, oy + (gx + gy) * 8 + 8 - ay)
    return im


def paste(dst, src, x, y):
    """그림 밖으로 나가는 부분은 잘라 내고 겹친다"""
    l, t = max(0, -x), max(0, -y)
    dst.alpha_composite(src, (x + l, y + t), (l, t))
