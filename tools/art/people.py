# 쿼터뷰 장면의 사람 조형 24×32. 사선 4방향(dr, dl, ur, ul) × 걷기 2프레임.
# 왼쪽 방향은 완성 그림을 뒤집지 않고, 그릴 때 x 좌표만 뒤집는다(kit.mx와 같은 규칙). 빛은 늘 왼쪽 위라
# 그늘, 망토 자락, 얼굴의 밝은 면이 방향마다 새로 정해진다.
from PIL import Image, ImageDraw

from kit import rim
from palette import MIX

W, H, M = 24, 32, 8  # M: 그리는 동안 둘레에 두는 여백


class Doll:
    def __init__(s, mirror):
        s.mirror = mirror
        s.im = Image.new("RGBA", (W + 2 * M, H + 2 * M)); s.px = s.im.load()

    def X(s, x): return (W - 1 - x if s.mirror else x) + M

    def put(s, x, y, c): s.px[s.X(round(x)), round(y) + M] = MIX[c] + (255,)

    def text(s, rows, x0, y0):
        for y, r in enumerate(rows):
            for x, c in enumerate(r):
                if c != ".": s.put(x0 + x, y0 + y, c)

    def part(s, shapes, cols, edge="K"):
        """도형을 채우고 빛 쪽(왼쪽 위)은 밝게, 그늘 쪽은 어둡게 바둑판으로 섞는다.
        cols: 세 색 'abc' 또는 다섯 단계 목록(두 글자 단계는 바둑판, 네 글자는 2×2 무늬)"""
        if isinstance(cols, str): cols = [cols[0], cols[0] + cols[1], cols[1], cols[1] + cols[2], cols[2]]
        k = Image.new("1", s.im.size); d = ImageDraw.Draw(k); g = k.load()
        for sh in shapes:
            pts = [(s.X(x), y + M) for x, y in sh[1]]
            if sh[0] == "p": d.polygon(pts, fill=1, outline=1)
            else: d.line(pts, fill=1, width=sh[2])
        Wk, Hk = s.im.size
        on = lambda x, y: 0 <= x < Wk and 0 <= y < Hk and g[x, y]
        for y in range(Hk):
            for x in range(Wk):
                if on(x, y):
                    up = next((i for i in range(1, 7) if not on(x - i // 2, y - i)), 7)
                    dn = next((i for i in range(1, 7) if not on(x + i // 2, y + i)), 7)
                    t = up / (up + dn); band = cols[0 if t < .3 else 1 if t < .46 else 2 if t < .62 else 3 if t < .8 else 4]
                    i = (x + y) % 2 if len(band) == 2 else (y % 2) * 2 + x % 2 if len(band) == 4 else 0
                    s.px[x, y] = MIX[band[i]] + (255,)
                elif edge and s.px[x, y][3] and any(on(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    s.px[x, y] = MIX[edge] + (255,)

    def done(s):
        b = s.im.getbbox(); assert b[0] >= M + 1 and b[1] >= M and b[2] <= M + W - 1 and b[3] <= M + H - 2, [v - M for v in b]
        im = rim(s.im.crop((M, M, M + W, M + H)))
        for y in range(29, 32):  # 발밑 그림자: 빈 칸에만
            for x in range(7 - (y == 29) + (y == 31), 17 + (y == 29) - (y == 31)):
                if im.getpixel((x, y))[3] == 0: im.putpixel((x, y), MIX["K"] + (255,))
        return im


# 근초고왕: 자주색 큰 소매 옷(R의 밝은 면에 n을 섞어 자주로 보이게), 금꽃 장식의 검은 관, 흰 가죽띠, 파란 바지, 검은 신, 파란 망토
ROBE = ["Rn", "RnRR", "R", "R", "RRRN"]
CAPE = "cnN"
TROUSER = "nNN"

# 머리(오른쪽 아래를 보는 얼굴, 11×12). 관 위의 금꽃 둘은 따로 그린다
HEAD_DR = """
...KKKK....
..KhHKKK...
.KhHKKKKK..
.KHKKKKKKK.
.KKKKKKKKK.
.KKsssssss.
.KbsBssBBs.
.KbsKssKss.
.Kbsssssbs.
..bsBKKBs..
...bsKKs...
....bKK....
""".split()
# 머리(오른쪽 위를 보는 뒷모습): 관과 상투 머리가 대부분, 오른쪽 끝에 귀와 볼 한 줄
HEAD_UR = """
...KKKK....
..KhHKKK...
.KhHKKKKK..
.KHKKKKKKK.
.KKKKKKKKK.
.KKHKKKKKb.
.KHKKKKKbs.
.KKKKKKKbs.
..KHKKKKbs.
...KKKKKb..
....bbbb...
.....bb....
""".split()
FLOWER = ["y.y", ".y.", ".b."]


def king(facing, f):
    back = facing[0] == "u"
    d = Doll(facing[1] == "l")
    sw = 1 if f else -1  # 소매와 망토 자락이 걸음에 따라 앞뒤로 흔들린다
    # 다리: 앞모습은 오른쪽 아래로, 뒷모습은 오른쪽 위로 걸어간다
    fwd, bwd = ((13, 25), (16, 28)), ((10, 25), (8, 28))
    if back: fwd, bwd = ((13, 25), (15, 27)), ((10, 25), (9, 29))
    near, far = (fwd, bwd) if f == 0 else (bwd, fwd)
    # 등 뒤 망토(앞모습에서는 어깨 너머와 옆 자락만 보인다)
    if not back: d.part([("p", [(8, 12), (16, 12), (18, 16), (19, 24), (17, 26), (7, 26), (4 + sw, 25), (6, 16)])], CAPE)
    d.part([("l", list(far), 3)], TROUSER); d.text(["KKH"], far[1][0] - 1, far[1][1])
    d.part([("l", list(near), 3)], TROUSER); d.text(["KKKH"], near[1][0] - 1, near[1][1])
    # 겉옷 몸판: 무릎 아래까지 내려오는 포
    d.part([("p", [(9, 13), (15, 13), (17, 17), (17, 25), (14, 26), (8, 26), (7, 23), (8, 16)])], ROBE)
    if not back:  # 앞섶: 왼쪽 위에서 오른쪽 아래로 여민 깃, 흰 가죽띠, 어깨에 걸친 망토와 끈
        d.part([("l", [(11, 13), (14, 17), (14, 25)], 1)], "NNN", None)
        d.part([("l", [(10, 13), (13, 17)], 1)], "www", None)
        d.part([("l", [(8, 20), (17, 20)], 2)], "whh", "K"); d.put(14, 20, "y"); d.put(14, 21, "y")
        d.part([("p", [(8, 12), (11, 12), (9, 16), (7, 16)])], CAPE)
        d.part([("p", [(14, 12), (16, 12), (18, 16), (16, 15)])], "nNN")
        d.put(11, 13, "y"); d.put(12, 14, "y")
    # 큰 소매 둘: 어깨에서 무릎 높이까지 넓게 늘어진다. 앞모습은 손이 소맷부리에 살짝 나온다
    fs = [(15, 13), (18, 15), (20, 21), (20 + sw, 24), (16 + sw, 24), (16, 18)]
    ns = [(9, 13), (6, 15), (4, 21), (4 - sw, 24), (8 - sw, 24), (9, 18)]
    if back: fs, ns = ns, fs
    d.part([("p", fs)], ROBE)
    d.part([("p", ns)], ROBE)
    for q in (fs, ns): d.part([("l", [q[3], q[4]], 1)], "yyy", None)  # 소맷부리 금선
    if back:  # 뒷모습: 망토가 어깨와 등을 덮고 무릎 위까지 내려온다
        d.part([("p", [(8, 12), (16, 12), (18, 15), (18 + sw, 24), (13, 25), (6 - sw, 24), (6, 15)])], CAPE)
        for a, b in (((9, 16), (8, 23)), ((12, 16), (12, 24)), ((16, 16), (17, 23))): d.part([("l", [a, b], 1)], "NNN", None)
        d.part([("l", [(8, 13), (16, 13)], 1)], "yyy", None)
    if not back:
        d.text(["ss", "bs"], 6 - sw, 25); d.text(["s", "b"], 18 + sw, 25)
    # 머리와 관
    d.text(HEAD_UR if back else HEAD_DR, 6, 1)
    for x0 in (5, 13):  # 관 양옆에 꽂은 금꽃
        d.text(FLOWER, x0, 0)
    return d.done()


WHO = {"geunchogo": king}


def person(who, facing, frame):
    assert facing in ("dr", "dl", "ur", "ul") and frame in (0, 1)
    return WHO[who](facing, frame)
