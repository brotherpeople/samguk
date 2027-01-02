# 맵 그림: 숲과 산은 이웃 칸과 이어진다
import math, random
from PIL import Image, ImageDraw
from palette import MIX

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
def dith(x, y, v): return v * 16 > BAYER[y % 4][x % 4] + .5

def terrain(MAP, f, T=32, pal=MIX):
    """MAP: 지형 글자 줄 목록, f: 물결 프레임(0, 1)"""
    NR, NC = len(MAP), len(MAP[0]); W, H = NC * T, NR * T; k = T / 32
    im = Image.new("RGB", (W, H)); p = im.load(); rnd = random.Random(7)
    def cell(x, y): return MAP[min(NR-1, max(0, int(y // T)))][min(NC-1, max(0, int(x // T)))]
    def wat(x, y):
        xx = x + (4*math.sin(y/(11*k)) + 2.5*math.sin(y/(4.3*k)+1))*k; yy = y + 3*k*math.sin(x/(7*k))
        return cell(xx, yy) in "wb"
    for y in range(H):
        for x in range(W):
            if wat(x, y):
                e = not wat(x-3*k, y) or not wat(x, y-4*k)
                e2 = not wat(x-7*k, y) or not wat(x+5*k, y) or not wat(x, y-7*k)
                c = "N" if e else ("n" if not e2 or not dith(x, y, .5) else "N")
                c = c if (y + f*2 + int(3*math.sin(x/(6*k)))) % max(5, int(13*k)) or (x // max(2,int(9*k))) * 7 % 5 > 2 or e else "c"
                p[x, y] = pal[c]
            else:
                e = wat(x+2*k, y) or wat(x-2*k, y) or wat(x, y+2*k) or wat(x, y-2*k)
                v = .5 + .5*math.sin(x/(37*k)+2*math.sin(y/(29*k)))
                p[x, y] = pal["s"] if e else pal["l" if dith(x, y, .55 + .35*v) else "g"]
    d = ImageDraw.Draw(im)
    # 마을 둘레의 평지 칸은 논밭(그림만, 규칙은 평지)
    fields = {(c+a, r+b_) for r, row in enumerate(MAP) for c, t in enumerate(row) if t == "v"
              for a in (-1, 0, 1) for b_ in (-1, 0, 1)
              if 0 <= c+a < NC and 0 <= r+b_ < NR and MAP[r+b_][c+a] == "g"}
    for _ in range(420):  # 풀포기
        x, y = rnd.randrange(W-4), rnd.randrange(3, H)
        if cell(x, y) == "g" and not wat(x, y) and not wat(x+4, y):
            tuft = rnd.random() < .12
            if any((int(a//T), int(b_//T)) in fields for a, b_ in ((x, y), (x+3, y), (x, y-2), (x+3, y-2))): continue  # 논밭에는 풀포기가 없다
            if tuft: d.point((x, y), pal["w"]); d.point((x+1, y), pal["y"])
            else:
                d.line((x, y-2, x+1, y), fill=pal["G"]); d.line((x+3, y-2, x+2, y), fill=pal["G"])
    for c, r in sorted(fields):  # 고랑 줄: 칸마다 이삭빛과 풀빛이 번갈아
        ear = "y" if (c + r) % 2 else "l"
        for yy in range(int(r*T+5*k), int((r+1)*T-4*k), 5):
            for xx in range(int(c*T+2*k), int((c+1)*T-2*k)):
                if (xx + yy*3) % 7:
                    d.point((xx, yy), pal[ear]); d.point((xx, yy+1), pal["G"])
        for i in range(T):  # 칸 둘레의 1px 논두렁(물 위에는 두지 않는다)
            for x, y in ((c*T+i, r*T), (c*T+i, (r+1)*T-1), (c*T, r*T+i), ((c+1)*T-1, r*T+i)):
                if not wat(x, y): p[x, y] = pal["B"]
    objs = []
    for r, row in enumerate(MAP):
        for c, t in enumerate(row):
            x, y = c*T, r*T
            if t == "b":
                for yy in range(T):
                    if yy < 6*k or yy > T-7*k: continue
                    for xx in range(T):
                        col = "B" if yy < 8*k or yy > T-9*k or xx % max(3, int(6*k)) == 0 else ("s" if yy < 11*k else "b")
                        p[x+xx, y+yy] = pal[col]
            if t == "r":  # 이웃한 길, 다리, 마을 쪽으로 이어진다
                arms = [(a, b_) for a, b_ in ((-1, 0), (1, 0), (0, -1), (0, 1))
                        if not (0 <= r+b_ < NR and 0 <= c+a < NC) or MAP[r+b_][c+a] in "rbv"]
                for yy in range(T):
                    for xx in range(T):
                        dx, dy = xx + .5 - T/2, yy + .5 - T/2
                        far = math.hypot(dx, dy)
                        for a, b_ in arms:
                            along = max(0, min(T/2, dx*a + dy*b_))
                            far = min(far, math.hypot(dx - a*along, dy - b_*along))
                        far += k*(math.sin((x+xx)/(5*k)) + math.sin((y+yy)/(5*k)))
                        if far < 8*k: p[x+xx, y+yy] = pal["s" if far < 6*k and dith(xx, yy, .8) else "b"]
            if t == "v":
                objs += [(y+14*k, "h", x+4*k), (y+19*k, "h", x+22*k), (y+31*k, "h", x+8*k)]
    # 덩어리 마스크: 옆 칸이 같은 지형이면 경계 없이 이어진다
    def mass(t, x, y, m):
        xx = x + 3*math.sin(y/7) + 1.5*math.sin(y/3.1); yy = y + 3*math.sin(x/8) + 1.5*math.sin(x/3.7)
        return all(cell(xx+a, yy+b_) == t for a, b_ in ((-m, 0), (m, 0), (0, -m), (0, m)))
    for y in range(H):
        for x in range(W):
            if mass("m", x, y, 1):
                e = not mass("m", x, y, 6)
                p[x, y] = pal[("g" if dith(x, y, .7) else "l") if e else ("G" if dith(x, y, .45) else "g")]
    for r in range(NR):  # 가로로 이어진 산 칸마다 능선 한 줄, 뒤에서 앞으로 겹침
        c = 0
        while c < NC:
            if MAP[r][c] != "m": c += 1; continue
            e = c
            while e < NC and MAP[r][e] == "m": e += 1
            up = r > 0 and any(MAP[r-1][q] == "m" for q in range(c, e))
            down = r < NR-1 and any(MAP[r+1][q] == "m" for q in range(c, e))
            for z in ((0, 1) if e-c > 1 else (0,)):  # 한 칸에 뒷능선과 앞능선
                objs.append(((r+1)*T - 2 - (12 if z == 0 and e-c > 1 else 0), "m", (c*T - 5 + (r*5+z*7) % 9, e*T + 5 - (r*7+z*4) % 9, (23 if z == 0 else 16) + 3*min(e-c, 4) + (4 if up and z == 0 else 0), r*2+z, c == 0, e == NC)))
            c = e
    row = 0
    for y in range(4, H+2, 6):  # 숲: 촘촘한 수관을 뒤에서 앞으로 겹친다
        row += 1
        for x in range((row % 2)*5, W, 10):
            xx, yy = x + rnd.randint(-2, 2), y + rnd.randint(-1, 1)
            if mass("f", xx, yy-3, 3): objs.append((yy+3, "t", (xx, not mass("f", xx, yy+7, 1), not mass("f", xx-7, yy-10, 1))))
    objs.sort(key=lambda o: o[0])
    def put(x, y, c):
        if 0 <= x < W and 0 <= y < H: p[int(x), int(y)] = pal[c]
    for y, t, x in objs:
        y = int(y)
        if t == "t":
            x, front, lit = x
            if front:
                for a in range(-6, 8): put(x+a, y+1, "G"); put(x+a, y+2, "G") if a % 2 else None
                for a in (0, 1):
                    for b_ in (-1, 0, 1): put(x+a, y+b_, "B")
            cy = y - 7; R = 6.6
            for dy in range(-7, 7):
                for dx in range(-7, 8):
                    q = math.hypot(dx, dy*1.05) + .8*math.sin(5*math.atan2(dy, dx)+x)
                    if q < R:
                        sh = (-dx*.8 - dy*1.3)/R
                        c = "K" if q > R-1 and sh < (-.1 if not front else .2) else "G" if q > R-1 or sh < -.5 else "g"
                        if c == "g":
                            if sh > .15 and dith(dx+20, dy+20, sh*(.95 if lit else .5)): c = "l"
                            elif dith(dx+20, dy+20, .3-sh*.5): c = "G"
                        put(x+dx, cy+dy, c)
        elif t == "m":
            x0, x1, H_, sd, open0, open1 = x; H_ = min(H_, y-2)
            def top(q):
                ed = min(30, (x1-x0)*.42); L = 1 if open0 else min(1, (q-x0)/ed); R_ = 1 if open1 else min(1, (x1-q)/ed)
                env = math.sin(max(0, L)*math.pi/2)**.8 * math.sin(max(0, R_)*math.pi/2)**.8
                u_ = .5 + .5*math.sin(q/17 + sd*2.3); v_ = .5 + .5*math.sin(q/7.3 + sd*1.7)
                return H_*env*(.55 + .36*u_ + .09*v_)
            for X in range(max(0, int(x0)), min(W, int(x1))):
                hh = top(X); sl = (top(X+3) - top(X-3))/6
                for dy in range(int(hh)):
                    yy = y - int(hh) + dy; f_ = dy/max(8, hh)
                    # 능선에서 아래로 갈라지는 골
                    sp = math.sin((X - dy*(.55 if sl < 0 else -.55))/4.1 + sd*1.9 + math.sin(dy/5))
                    lum = .56 + sl*.62 + .27*sp - .12*f_
                    if dy < 1: c = "K" if sl < -.12 else "B"
                    elif lum > .62: c = "s" if dith(X, yy, (lum-.45)*1.5) else "b"
                    elif lum > .3: c = "b" if dith(X, yy, (lum-.2)*2.6) else "B"
                    else: c = "B" if dith(X, yy, .75) else "K"
                    if f_ > .22 and dith(X, yy, (f_-.26)*1.3 + (.25 if sp < 0 else -.04)):
                        c = "g" if lum > .52 and dith(X+1, yy+2, .8) else "G"
                    if dy > hh-3 and (X*7+dy*3) % 4 == 0: continue
                    put(X, yy, c)
        else:
            x = int(x); w, h = max(4, int(8*k)), max(3, int(6*k))
            for dx in range(-w+1, w):
                for dy in range(-h+1, 1): put(x+dx, y+dy, "K" if abs(dx) == w-1 or dy == 0 else "w" if dith(dx+20, -dy, .85) else "s")
            put(x, y-1, "B"); put(x, y-2, "B"); put(x+1, y-1, "B"); put(x+1, y-2, "B")
            for dy in range(h+1):
                q = w + 2 - ((h-dy)/h)**2*w*.7
                for dx in range(-int(q), int(q)+1):
                    c = "K" if dy == 0 or abs(dx) == int(q) or dy == h else "y" if dith(dx+20, dy, .75-dx/w*.4) else "b"
                    put(x+dx, y-2*h+dy+2, c)
    return im
