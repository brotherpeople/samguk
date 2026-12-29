# 32×32 병사 그림 도구: nations.draw 안의 도우미를 밖으로 꺼낸 것
import math
from PIL import Image, ImageDraw
from palette import MIX

def mx(x, mirror):
    """왼쪽 그림은 완성 그림을 뒤집지 않고, 그릴 때 x 좌표를 뒤집는다"""
    return 31 - x if mirror else x

def outline(im):
    """얇은 윤곽선: 칸 안의 빈 픽셀에만 1픽셀. 빛은 늘 왼쪽 위: 그늘 쪽은 검정, 빛 쪽은 짙은 갈색"""
    p = im.load(); o = im.copy(); q = o.load()
    on = lambda x, y: 0 <= x < 32 and 0 <= y < 32 and p[x, y][3]
    for y in range(32):
        for x in range(32):
            if not on(x, y):
                if on(x-1, y) or on(x, y-1): q[x, y] = MIX["K"] + (255,)
                elif on(x+1, y) or on(x, y+1): q[x, y] = MIX["B"] + (255,)
    return o

class Cv:
    def __init__(s, cloth="wyb", horse="whHK", extra=None, mirror=False):
        s.mirror = mirror
        m = dict(MIX); m["x"] = MIX["r"]
        m["q"], m["r"], m["R"] = [MIX[c] for c in cloth]
        m["O"], m["o"], m["u"], m["U"] = [MIX[c] for c in horse]
        m.update({k: MIX[v] for k, v in (extra or {}).items()})
        s.m = m; s.im = Image.new("RGBA", (48, 48)); s.px = s.im.load()

    def put(s, x, y, c): s.px[mx(round(x), s.mirror)+8, round(y)+8] = s.m[c] + (255,)
    def empty(s, x, y): return s.px[mx(x, s.mirror)+8, y+8][3] == 0
    def text(s, rows, x0, y0, rm=None):
        for y, r in enumerate(rows):
            for x, c in enumerate(r):
                if c != ".": s.put(x+x0, y+y0, (rm or {}).get(c, c))
    def line(s, a, b, c):
        n = max(abs(a[0]-b[0]), abs(a[1]-b[1]), 1)
        for i in range(n+1): s.put(round(a[0]+(b[0]-a[0])*i/n), round(a[1]+(b[1]-a[1])*i/n), c)
    def part(s, shapes, cols, edge="K"):
        """도형을 채우고 위는 밝게 아래는 어둡게, 둘레에 edge 색 테두리"""
        k = Image.new("1", (48, 48)); d = ImageDraw.Draw(k); g = k.load()
        for sh in shapes:
            pts = [(mx(x, s.mirror)+8, y+8) for x, y in sh[1]]
            if sh[0] == "p": d.polygon(pts, fill=1, outline=1); continue
            for a, b in zip(pts, pts[1:] or pts):
                n = int(max(abs(a[0]-b[0]), abs(a[1]-b[1]), 1)*2); r = sh[2]/2
                for i in range(n+1):
                    cx, cy = a[0]+(b[0]-a[0])*i/n, a[1]+(b[1]-a[1])*i/n
                    for yy in range(int(cy-r), int(cy+r)+2):
                        for xx in range(int(cx-r), int(cx+r)+2):
                            if (xx-cx)**2+(yy-cy)**2 <= r*r+.2: g[xx, yy] = 1
        on = lambda x, y: 0 <= x < 48 and 0 <= y < 48 and g[x, y]
        for y in range(48):
            for x in range(48):
                if on(x, y):
                    up = next((i for i in range(1, 9) if not on(x-i//2, y-i)), 9); dn = next((i for i in range(1, 9) if not on(x+i//2, y+i)), 9)
                    t = up/(up+dn); ck = (x+y) % 2
                    c = cols[0] if t < .3 else (cols[0] if ck else cols[1]) if t < .46 else cols[1] if t < .62 else (cols[1] if ck else cols[2]) if t < .8 else cols[2]
                    s.px[x, y] = s.m[c] + (255,)
                elif edge and s.px[x, y][3] and any(on(x+a, y+b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))): s.px[x, y] = s.m[edge] + (255,)
    def disc(s, cx, cy, r, cols, edge="K"): s.part([("l", [(cx, cy), (cx, cy)], r*2)], cols, edge)
    def spear(s, a, b, tip, w=1.6):
        s.part([("l", [a, b], w)], "bbB"); dx, dy = tip[0]-b[0], tip[1]-b[1]; L = math.hypot(dx, dy); n = (-dy/L*1.5, dx/L*1.5)
        mid = (b[0]+dx*.2, b[1]+dy*.2)
        s.part([("p", [b, (mid[0]+n[0], mid[1]+n[1]), tip, (mid[0]-n[0], mid[1]-n[1])])], "wwh")
    def shadow(s, a=4, z=27):
        for y in range(28, 31):
            for x in range(a+y-28, z+1-(30-y)):
                if s.empty(x, y): s.put(x, y, "K")
    def done(s, name="?"):
        b = s.im.getbbox(); assert b[0] >= 9 and b[1] >= 9 and b[2] <= 39 and b[3] <= 39, (name, [v-8 for v in b])
        return outline(s.im.crop((8, 8, 40, 40)))


# 이야기 장면 그림(사람, 얼굴, 쿼터뷰, 대화창, 지도)이 함께 쓰는 크기 자유 도구
def paint(im, rows, x0=0, y0=0, rm=None):
    """글자 그림을 찍는다. '.'은 건너뛴다. rm으로 글자를 다른 색 글자로 바꾼다"""
    px = im.load()
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            c = (rm or {}).get(c, c)
            if c != "." and 0 <= x0+x < im.width and 0 <= y0+y < im.height: px[x0+x, y0+y] = MIX[c] + (255,)

def shade(im, shapes, cols, edge=None, reach=9):
    """part()를 아무 크기 그림에 쓴다. shapes: ("p", 점들) 다각형, ("e", (x0, y0, x1, y1)) 타원, ("l", 점들, 굵기) 선.
    빛은 왼쪽 위. cols는 밝은 면, 중간, 그늘의 세 색이고 사이는 바둑판으로 섞는다.
    cols에 다섯 단계 목록을 주면 단계마다 한 글자(단색), 두 글자(바둑판), 네 글자(2×2 무늬)를 쓴다"""
    if isinstance(cols, str): cols = [cols[0], cols[0] + cols[1], cols[1], cols[1] + cols[2], cols[2]]
    W, H = im.size; k = Image.new("1", (W, H)); d = ImageDraw.Draw(k); g = k.load(); px = im.load()
    for sh in shapes:
        if sh[0] == "l": d.line(sh[1], fill=1, width=sh[2])
        else: (d.polygon if sh[0] == "p" else d.ellipse)(sh[1], fill=1, outline=1)
    on = lambda x, y: 0 <= x < W and 0 <= y < H and g[x, y]
    for y in range(H):
        for x in range(W):
            if on(x, y):
                up = next((i for i in range(1, reach) if not on(x-i//2, y-i)), reach); dn = next((i for i in range(1, reach) if not on(x+i//2, y+i)), reach)
                t = up/(up+dn); band = cols[0 if t < .3 else 1 if t < .46 else 2 if t < .62 else 3 if t < .8 else 4]
                i = (x+y) % 2 if len(band) == 2 else (y % 2)*2 + x % 2 if len(band) == 4 else 0  # same phase as terrain.dith: first colour on even x+y
                px[x, y] = MIX[band[i]] + (255,)
            elif edge and px[x, y][3] and any(on(x+a, y+b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))): px[x, y] = MIX[edge] + (255,)

def rim(im):
    """outline()을 아무 크기 그림에: 그늘 쪽(오른쪽 아래)은 검정, 빛 쪽은 짙은 갈색"""
    p = im.load(); o = im.copy(); q = o.load(); W, H = im.size
    on = lambda x, y: 0 <= x < W and 0 <= y < H and p[x, y][3]
    for y in range(H):
        for x in range(W):
            if not on(x, y):
                if on(x-1, y) or on(x, y-1): q[x, y] = MIX["K"] + (255,)
                elif on(x+1, y) or on(x, y+1): q[x, y] = MIX["B"] + (255,)
    return o
