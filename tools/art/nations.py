# 나라별 병종 시안: 백제(노랑, 투구와 깃), 고구려(빨강, 깃털 모자), 신라(파랑, 장식 없는 투구)
import math
from PIL import Image, ImageDraw
from kit import mx, outline
from palette import MIX
from units import HEAD, HEAD_S, TORSO, LEGS, RIDER

# 0 백제, 1 고구려, 2 신라, 3 마한, 4 가야. 마한·가야 부대는 아군으로 합류한 것이라 등에 백제 노랑 깃발을 꽂는다
CL = ["wyb", "srR", "cnN", "lgG", "nnN"]; HC = ["whHK", "sbBK", "hHBK", "whHK", "whHK"]
TUNIC = {"h": "r", "w": "q", "H": "R"}
GOLD = {"h": "b", "w": "y", "H": "B"}

def headx(rows, style, nat):
    """띠(yyyy) 줄 위는 투구, 아래는 얼굴. helm: 투구, cap: 깃털 모자, band: 머리띠, knot: 상투"""
    bi = next(i for i, r in enumerate(rows) if "yyyy" in r)
    if style == "helm":
        return [r.replace("y", "c") if nat == 2 and i < bi else r for i, r in enumerate(rows)]
    out = [list(r) for r in rows]
    for i in range(bi+1, len(rows)):
        out[i] = list(rows[i].replace("H", "K").replace("h", "K").replace("w", "s"))
    br = rows[bi]; l = len(br) - len(br.lstrip(".")); r = len(br.rstrip(".")) - 1
    for i in range(bi):
        for x, c in enumerate(rows[i]):
            if c != ".": out[i][x] = "K" if style != "cap" else "."
    if style == "cap":  # 고깔 모양 절풍에 새 깃 두 가닥
        out[bi] = list("." * l + "R" * (r-l+1) + "." * (len(br)-r-1))
        for k, i in enumerate((bi-1, bi-2)):
            a, z = l+1+k, r-1-k
            for x in range(a, z+1): out[i][x] = "q" if x == a else "R" if x == z else "r"
        for i in range(bi-2):
            out[i][l+1-(i < 1)] = "w"; out[i][r-1+(i < 1)] = "w"
        out[bi-2][l+1] = "w"; out[bi-2][r-1] = "w"
    elif style == "band":
        out[bi] = list("." * l + "q" + "r" * (r-l-1) + "R" + "." * (len(br)-r-1))
    elif style == "mahan":  # 초록 끈으로 묶은 상투
        out[bi] = list("." * l + "q" + "r" * (r-l-1) + "R" + "." * (len(br)-r-1))
        top = next(i for i in range(bi) if rows[i].strip("."))
        xs = [x for x, c in enumerate(rows[top]) if c != "."]
        for x in xs: out[top][x] = "r"
        if top > 0:
            for x in xs: out[top-1][x] = "K"
    else:  # 상투에 붉은 꽃
        out[bi] = list("." * l + "K" * (r-l+1) + "." * (len(br)-r-1))
        top = next(i for i in range(bi) if rows[i].strip("."))
        xs = [x for x, c in enumerate(rows[top]) if c != "."]
        for x in xs: out[top][x] = "K"
        if top > 0: out[top-1][xs[0]] = "K"
        out[top][xs[-1]+1] = "x"; out[top+1][xs[-1]+2] = "x"
    return ["".join(r) for r in out]

def draw(line_, nat, tier, f, pal=MIX, mirror=False):
    m = dict(pal); m["x"] = pal["r"]
    m["q"], m["r"], m["R"] = [pal[c] for c in CL[nat]]
    m["O"], m["o"], m["u"], m["U"] = [pal[c] for c in HC[nat]]
    im = Image.new("RGBA", (48, 48)); px = im.load()
    def put(x, y, c): px[mx(x, mirror)+8, y+8] = m[c] + (255,)
    def empty(x, y): return px[mx(x, mirror)+8, y+8][3] == 0
    def done():
        b = im.getbbox(); assert b[0] >= 9 and b[1] >= 9 and b[2] <= 39 and b[3] <= 39, (line_, nat, tier, f, [v-8 for v in b])
        return im.crop((8, 8, 40, 40))
    def text(rows, x0, y0, rm=None):
        for y, r in enumerate(rows):
            for x, c in enumerate(r):
                if c != ".": put(x+x0, y+y0, (rm or {}).get(c, c))
    def line(a, b, c):
        n = max(abs(a[0]-b[0]), abs(a[1]-b[1]), 1)
        for i in range(n+1): put(round(a[0]+(b[0]-a[0])*i/n), round(a[1]+(b[1]-a[1])*i/n), c)
    def part(shapes, cols, edge="K", scale=False):
        k = Image.new("1", (48, 48)); d = ImageDraw.Draw(k); g = k.load()
        for s in shapes:
            pts = [(mx(x, mirror)+8, y+8) for x, y in s[1]]
            if s[0] == "p": d.polygon(pts, fill=1, outline=1); continue
            for a, b in zip(pts, pts[1:]):
                n = int(max(abs(a[0]-b[0]), abs(a[1]-b[1]), 1)*2); r = s[2]/2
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
                    if cols == H3: c = cols[0] if t < .5 else (cols[0] if ck else cols[1]) if t < .62 else cols[1] if t < .84 else cols[2]
                    if scale: c = "H" if y % 3 == 2 else ("w" if t < .55 else "h") if (x+(y//3)*2) % 3 else ("h" if t < .6 else "H")
                    px[x, y] = m[c] + (255,)
                elif px[x, y][3] and any(on(x+a, y+b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))): px[x, y] = m[edge] + (255,)
    def spear(a, b, tip, w=1.6):
        part([("l", [a, b], w)], "bbB"); dx, dy = tip[0]-b[0], tip[1]-b[1]; L = math.hypot(dx, dy); n = (-dy/L*1.5, dx/L*1.5)
        mid = (b[0]+dx*.2, b[1]+dy*.2)
        part([("p", [b, (mid[0]+n[0], mid[1]+n[1]), tip, (mid[0]-n[0], mid[1]-n[1])])], "wwh")
    def feather(pts):
        i = 0
        for a, b in zip(pts, pts[1:]):
            n = max(abs(a[0]-b[0]), abs(a[1]-b[1]))
            for k in range(n):
                x, y = round(a[0]+(b[0]-a[0])*k/n), round(a[1]+(b[1]-a[1])*k/n); band = i % 4 == 3
                put(x, y+1, "B" if band else "R"); put(x, y, "B" if band else "q" if i > 5 else "r"); i += 1
        put(*pts[-1], "w")
    H3, E = "Oou", "u"
    top = tier == 2
    # 나라와 단계에 따른 모습
    if line_ == "horse" or (line_ == "bow" and nat == 1):
        style = "knot" if (nat, line_, top) == (2, "horse", True) else "helm" if nat != 1 or (line_ == "horse" and top) else "cap"
    else:
        style = "band" if (nat, line_, top) == (0, "bow", True) else "cap" if nat == 1 else "mahan" if nat == 3 else "helm"
    rm = TUNIC if tier == 0 or (nat, line_, top) == (2, "horse", True) else GOLD if nat == 0 and top else None
    weapon = {(1, "foot"): "axe", (2, "foot"): "pike", (2, "bow"): "xbow", (2, "horse"): "sword"}.get((nat, line_), None) if top else None

    if line_ in ("foot", "bow") and not (line_ == "bow" and nat == 1):
        x0 = 6; b = f + 1
        if line_ == "foot" and nat == 0 and top:  # 황기군: 등에 꽂은 노란 군기
            part([("l", [(4, 26), (4, 1)], 1.4)], "bbB", "K")
            part([("p", [(5, 1), (12, 2-f), (11, 5), (12, 9-f), (5, 9)])], "wyb", "K"); line((7, 3), (7, 7), "x"); line((8, 4), (9, 4), "x")
        elif line_ == "foot" and style == "helm" and nat == 0:
            feather([(12, 1+b), (8, b), (4, b), (1, 2+b)]); feather([(11, 3+b), (7, 3+b), (3, 5+b), (1, 8+b)])
            if top: feather([(10, 5+b), (7, 6+b), (5, 9+b)])
        if nat >= 3:  # 백제 노랑 깃발
            part([("l", [(5, 26), (5, 1)], 1.4)], "bbB", "K")
            part([("p", [(6, 1), (12, 1+f), (10, 4), (12, 7+f), (6, 7)])], "wyy", "K")
        if line_ == "bow":
            for i, c in enumerate("wyw"): line((2+i*2, 5+b), (4+i, 11+b), "B" if i % 2 else "b"); put(2+i*2, 4+b, c); put(2+i*2, 5+b, c); put(3+i*2, 5+b, c)
            part([("l", [(5, 12+b), (9, 21+b)], 3)], "sbB"); line((4, 12+b), (6, 11+b), "y")
        legs = LEGS[f].split(); legs.pop(1); tor = list(TORSO); tor.pop(3)
        if line_ == "foot": text(legs, x0, 22)
        else:
            part([("l", [(16, 23), (12, 26)], 4.6)], "rRR", "K"); part([("l", [(11, 26), (8, 28)], 3)], "hHH", "K"); text(["bBB.", "bbBB"], 6, 29)
            part([("l", [(13, 23), (17, 26)], 5)], "qrR", "K"); part([("l", [(18, 26), (19, 28)], 3)], "whH", "K"); text(["bbB..", "sbbBB"], 18, 29)
        text(tor, x0, 13+b, rm)
        hd = headx(HEAD_S if line_ == "foot" else HEAD, style, nat); text(hd, x0, b+(line_ == "foot"))
        for y in range(28, 31):
            for x in range(4+y-28, 28-(30-y)):
                if empty(x, y): put(x, y, "K")
        if line_ == "foot":
            if weapon == "axe":  # 두 손으로 비껴 든 큰 도끼
                part([("l", [(9, 27), (24, 4+b)], 2)], "sbB", "K")
                part([("p", [(22, 6+b), (25, b), (30, 2+b), (30, 9+b), (26, 10+b)])], "wwh", "K"); line((29, 2+b), (29, 9+b), "w")
                part([("l", [(21, 5+b), (19, 3+b)], 1.6)], "hHH", "K")
                text(["ss", "sb"], 18, 14+b); text(["ss", "sb"], 12, 21+b)
            elif weapon == "pike":  # 칸을 가로지르는 긴 창
                spear((10, 28), (26, 5+b), (30, b), 1.6); part([("l", [(25, 7+b), (23, 9+b)], 1.6)], "qrR", "K"); text(["ss", "sb"], 18, 15+b)
            else:
                part([("p", [(21, 13+b), (27, 4+b), (30, b), (28, 6+b), (24, 15+b)])], "wwh", "K"); line((23, 13+b), (29, 2+b), "h"); put(30, b, "w")
                part([("l", [(21, 12+b), (25, 16+b)], 1.5)], "yyb", "K")
                part([("l", [(20, 14+b), (24, 19+b), (21, 18+b)], 2.4)], "qrR", "K"); line((22, 15+b), (20, 18+b), "B"); text(["ss", "sb"], 20, 16+b)
                text([".yy.", "yKKy", "yKKy", ".yb."], 17, 18+b)
            if tier >= 1 and weapon != "axe":
                cx, cy = 7, 20+b; rim = "y" if nat == 0 else "s"
                for y in range(-8, 9):
                    for x in range(-6, 7):
                        q = math.hypot(x/6.4, y/8.4)
                        if q < 1:
                            c = "R" if q > .86 else rim if q > .7 else ("K" if q > .27 else "w" if x+y < 0 else "y") if q < .4 else ("q" if (x+y) % 2 else "r") if x+y*.8 < -2 else "r" if x+y*.8 < 3 or (x+y) % 2 else "R"
                            put(cx+x, cy+y, c)
                        elif q < 1.18 and x > 0 and not empty(cx+x, cy+y): put(cx+x, cy+y, "K")
        elif weapon == "xbow":  # 가슴 앞에 수평으로 든 쇠뇌
            part([("l", [(14, 16+b), (28, 15+b)], 2.4)], "sbB", "K")
            part([("l", [(25, 8+b), (27, 11+b), (27, 19+b), (25, 22+b)], 2)], "hHB", "K")
            line((25, 8+b), (21, 15+b), "w"); line((21, 15+b), (25, 22+b), "w"); line((19, 14+b), (30, 14+b), "w")
            text(["ss", "sb"], 15, 15+b); text(["ss", "sb"], 22, 16+b)
        else:
            pull = 15 if f else 19
            part([("l", [(22, 2), (26, 5), (29, 11), (29, 20), (26, 26), (22, 29)], 2.2)], "sbB")
            line((22, 2), (pull, 15+b), "w"); line((pull, 15+b), (22, 29), "w")
            part([("l", [(20, 15+b), (26, 15+b)], 4.6)], "qrR"); part([("l", [(27, 15+b), (28, 15+b)], 3.4)], "ssb")
            line((pull, 14+b), (30, 14+b), "w"); part([("l", [(pull-1, 15+b), (pull, 15+b)], 2.6)], "ssb")
        return done()

    arm = (nat, line_, top) == (1, "horse", True); mane = "HHK" if nat == 0 else "BBK"; archer = line_ == "bow"
    for y in range(29, 31):
        for x in range(4, 27): put(x, y, "K")
    rx, ry = 7, 1+f
    tail = [(5, 17), (3, 18), (2+f, 21)]
    far = [[(11, 22), (10, 26), (11, 29)], [(21, 21), (25, 25), (24, 29)]]
    body = [("l", [(9, 20), (19, 19)], 10)]
    h_ = f; neck = [("p", [(17, 15), (21, 21), (25, 15), (25, 9+h_), (21, 9+h_)])]
    head = [("p", [(21, 7+h_), (25, 6+h_), (30, 12+h_), (30, 14+h_), (27, 15+h_), (23, 12+h_)]), ("l", [(22, 4+h_), (23, 7+h_)], 1.8)]
    mn = [(21, 8+h_), (18, 11+h_), (16, 14)]; near = [[(8, 22), (6, 26), (7, 29)], [(19, 22), (20, 26), (18, 29)]]
    eye, bit = (25, 9+h_), [(27, 11+h_), (25, 14+h_)]; rein = [(25, 14+h_), (16, 14)]
    cloth = [(9, 15), (16, 15), (17, 21), (9, 21)]; leg = [(12, 16), (15, 18)]; boot = [(15, 19), (14, 23)]
    skirt = [(4, 17), (21, 15), (24, 25), (4, 26)]; shaft = ((12, 23), (19, 7+f), (21, 1+f)); sword = [(17, 11+f), (18, 9+f), (25, 2+f)]
    hoof = [(6, 29), (17, 29), (11, 29), (23, 29)]
    if f:
        far = [[(11, 22), (9, 25), (10, 27)], [(21, 21), (23, 25), (22, 29)]]; near = [[(8, 22), (6, 26), (8, 29)], [(19, 22), (23, 24), (21, 27)]]
        hoof = [(7, 29), (20, 27), (10, 27), (21, 29)]
    tack = "y" if nat != 1 else "r"
    part([("l", tail, 2.4)], mane, E); put(tail[2][0], 23, mane[1]); put(tail[2][0]+(0 if f else -1), 24, mane[1])
    for q in far: part([("l", q, 1.5)], "uuU")
    part(body, H3, E, arm); part(neck, H3, E, arm)
    part(head, H3, E, arm); part([("l", mn, 2.8)], mane, E)
    for q in near: part([("l", q[:2], 2.8), ("l", q[1:], 1.4)], H3, E)
    for x, y in hoof: put(x, y, "B"); put(x+1, y, "B"); put(x, y+1, "K"); put(x+1, y+1, "K")
    if arm: part([("p", skirt)], H3, "K", True); line(skirt[-1], skirt[-2], "r"); line(skirt[-2], skirt[-3], "r")
    put(*eye, "K"); put(eye[0]+1, eye[1], "K"); line(*bit, tack); line(*rein, tack)
    if (nat, line_, top) == (0, "horse", True):  # 한성 정기: 붉은 말 장식
        for x, y in ((22, 3+h_), (23, 3+h_), (22, 2+h_), (19, 17), (21, 19), (23, 17)): put(x, y, "x")
    part([("p", cloth)], "qrR", "K"); line(cloth[2], cloth[3], "y" if nat else "r"); line(cloth[3], cloth[0], "y" if nat else "r")
    part([("l", leg, 4.4)], "qrR", "K"); part([("l", boot, 2.8)], "bbB", "K")
    if style == "helm" and nat == 0:
        feather([(rx+4, ry), (rx, ry), (rx-3, ry+1), (rx-5, ry+3)]); feather([(rx+2, ry+2), (rx-1, ry+3), (rx-3, ry+6), (rx-4, ry+8)])
    if archer and top:  # 맥궁수: 등에 멘 화살통
        part([("l", [(5, ry+8), (8, ry+16)], 2.6)], "sbB", "K")
        for i, c in enumerate("wxw"): put(4+i, ry+6+(i % 2), c); put(4+i, ry+7, c)
    text(headx(RIDER[:9], style, nat), rx, ry); text(RIDER[9:], rx, ry+9, rm)
    if weapon == "sword":
        part([("l", [(rx+9, 12), sword[0]], 3.4)], "qrR", "K"); part([("l", sword[1:], 2)], "wwh", "K"); part([("l", [(sword[0][0]-1, sword[0][1]-1), (sword[0][0]+2, sword[0][1])], 1.4)], "yyb", "K")
    elif archer:  # 말 위에서 활을 당긴다
        part([("l", [(21, 2+f), (24, 6+f), (25, 11+f), (24, 16+f), (21, 20+f)], 1.8)], "sbB", "K")
        pull = 15 if f else 17
        line((21, 2+f), (pull, 11+f), "w"); line((pull, 11+f), (21, 20+f), "w"); line((pull, 11+f), (29, 11+f), "w")
        text(["ss", "sb"], 23, 10+f); text(["ss", "sb"], pull-1, 11+f)
        if top: put(rx+2, ry, "w"); put(rx+7, ry, "w")
    else:
        spear(*shaft); part([("l", [(shaft[1][0]-1, shaft[1][1]+1), (shaft[1][0]-2, shaft[1][1]+3)], 1.6)], "qrR", "K"); text(["ss", "sb"], 16, 12+f)
    if arm:
        line((rx+2, ry+2), (rx+1, ry), "w"); line((rx+7, ry+2), (rx+8, ry), "w"); line((rx+8, ry+2), (rx+9, ry), "h")
    return done()

def unit32(line_, nat, tier, f, mirror=False):
    if (nat, line_, tier) == (1, "foot", 2):
        from special import mace; return mace(f, mirror)
    return outline(draw(line_, nat, tier, f, mirror=mirror))
