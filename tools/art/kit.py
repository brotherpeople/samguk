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
