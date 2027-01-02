# 쿼터뷰 장면의 사람 조형 24×32. 사선 4방향(dr, dl, ur, ul) × 걷기 2프레임. 사람마다 LOOKS의 옷, 쓰개, 수염, 든 것이 다르다.
# 왼쪽 방향은 완성 그림을 뒤집지 않고, 그릴 때 x 좌표만 뒤집는다(kit.mx와 같은 규칙). 빛은 늘 왼쪽 위라
# 그늘, 망토 자락, 얼굴의 밝은 면이 방향마다 새로 정해진다.
from PIL import Image

from kit import rim, shade
from palette import MIX

W, H, M = 24, 32, 8  # M: 그리는 동안 둘레에 두는 여백


class Doll:
    def __init__(s, mirror, k=1.0):
        s.mirror = mirror; s.k = k  # k: 키 비율(아이는 작다). 발밑 y=29를 두고 위로 줄인다
        s.im = Image.new("RGBA", (W + 2 * M, H + 2 * M)); s.px = s.im.load()

    def X(s, x): return (W - 1 - x if s.mirror else x) + M

    def Y(s, y): return 29 - (29 - y) * s.k

    def put(s, x, y, c): s.px[s.X(round(x)), round(y) + M] = MIX[c] + (255,)

    def text(s, rows, x0, y0, rm=None):
        """글자 그림은 줄이지 않고 자리만 옮긴다. rm: 글자를 다른 색 글자로 바꾼다"""
        y0 = round(s.Y(y0))
        for y, r in enumerate(rows):
            for x, c in enumerate(r):
                c = (rm or {}).get(c, c)
                if c != ".": s.put(x0 + x, y0 + y, c)

    def part(s, shapes, cols, edge="K"):
        """kit.shade에 x를 뒤집고 키를 줄인 점을 넘긴다. 빛은 그림 기준으로 늘 왼쪽 위다"""
        shade(s.im, [(sh[0], [(s.X(x), s.Y(y) + M) for x, y in sh[1]], *sh[2:]) for sh in shapes], cols, edge, reach=7)

    def done(s):
        b = s.im.getbbox(); assert b[0] >= M + 1 and b[1] >= M and b[2] <= M + W - 1 and b[3] <= M + H - 1, [v - M for v in b]
        im = rim(s.im.crop((M, M, M + W, M + H)))
        for y in range(29, 32):  # 발밑 그림자: 빈 칸에만, 바둑판으로 성글게 찍어 검은 신과 갈라 보이게 한다
            for x in range(6 + (y == 31) * 2, 18 - (y == 31) * 2):
                if im.getpixel((x, y))[3] == 0 and (x + y) % 2 == 0: im.putpixel((x, y), MIX["K"] + (255,))
        return im


    def dot(s, x, y, c): s.put(x, s.Y(y), c)


# 머리 10칸 폭. 앞모습(dr)은 얼굴이 오른쪽으로 쏠리고 왼쪽에 귀와 뒷머리, 코끝이 오른쪽으로 나온다.
# 글자: Q 머리카락(사람마다 색), s/b 살갗, K 눈, B 입. 위 네 줄이 머리쓰개, 아래 여섯 줄이 얼굴이다
FACE = """
.QQsssss..
.QbsKssKs.
.Qbsssssss
..bsssBss.
...bssss..
....bbb...
""".split()
# 수염: 얼굴 아래 세 줄(입, 턱, 턱끝)을 덮어 쓴다. 넷째 줄은 가슴 위로 내려온다
BEARD = {
    "short": ["..bssBKKs.", "...bsKKs..", "....bKK..."],
    "thin": ["..bssKsKs.", "...bssK...", "....bKb...", ".....K...."],
    "long": ["..bsQQQQs.", "...QQQQQ..", "....QQQ...", ".....Q...."],
    "stubble": ["..bsHsBHs.", "...bHsH...", "....bbb..."],
    "mustache": ["..bsKKKss.", "...bssss..", "....bbb..."],
    "lips": ["..bsssrss.", "...bssss..", "....bbb..."],
    "chinstrap": ["..KssKKKs.", "...KssKK..", "....KKK..."],
    "goatee": ["..bssKKKs.", "...bsKKs..", "....bKK...", ".....K...."],
}
# 머리쓰개 위 네 줄(위로 더 솟는 것은 앞에 줄을 더 둔다). 마지막 줄 다음이 얼굴 첫 줄이다
TOP = {
    "crown": ["...KKKK...", "..KhHKKK..", ".KhHKKKKK.", ".KKKKKKKK."],  # 왕: 검은 비단 관
    "cap": ["....KKK...", "...KhKKK..", "..KhKKKKK.", ".KyKKKKKyK"],  # 태자: 금테 두른 낮은 검은 관
    "gauze": ["...KKKK...", "..KHKKKK..", "..KHKKKK..", "..KHKKKK..", ".KKKKKKKK.", ".KKKKKKKKK"],  # 박사: 높은 검은 사(紗) 관
    "helm": ["....P.....", "...PP.....", "...HhhH...", "..HhwhHHK.", ".HhhhhHHHK", ".KHHHHHHKK"],  # 쇠투구와 술
    "leather": ["...BBBB...", "..BbsbbB..", ".BbbbbbbB.", ".BBBBBBBBK"],  # 낡은 가죽 모자
    "band": ["....QQ....", "...QhQQ...", "..QQQQQQQ.", ".QPPPPPPPQ"],  # 상투에 머리띠
    "wrap": ["...PPPP...", "..PyyyyP..", ".PyyyyyyP.", ".PPPPPPPP."],  # 머리를 감싼 천
    "bun": ["..........", "...QQQQQ..", ".QQQhhQQQ.", "QyQQQQQQQ."],  # 쪽 찐 머리와 비녀
    "hood": ["...nnnn...", "..ncnnnN..", ".ncnnnnNN.", ".nnnnnnNNN"],  # 두건
    "silver": ["....wh....", "...KhwKK..", "..KhKwKKK.", ".KHKKKKKHK"],  # 벼슬아치: 은꽃을 꽂은 검은 관
    "kerchief": ["..........", "...hhhh...", ".hhhhhhhH.", "HHHHHHHHHH"],  # 빛바랜 베 수건
    "white_crown": ["...wwww...", "..wwwwwh..", ".wwwwwwwh.", ".yyyyyyyy."],  # 고구려 왕의 흰 비단 관과 금테
    "feather": [".w.....w..", ".w.....w..", "..wrrrrw..", "..rrrrrR..", ".rrrrrrRR.", ".yyyyyyyyR"],  # 새 깃 둘을 꽂은 절풍
    "tufts": ["..........", "..Q....Q..", ".QQQ..QQQ.", ".QQQQQQQQ."],  # 아이의 쌍상투
    "topknot": ["....KK....", "....Kh....", "....ll....", "...QhQQ...", "..QQQQQQQ.", ".gggggggg."],  # 아지: 초록 끈으로 묶은 높은 상투
    "iron": ["....hH....", "...HwhH...", "..HwhhhHH.", ".HwhhhhhHK", "KHHHHHHHHK"],  # 목라근자: 챙 두른 쇠투구
    "gaya": ["....yy....", "....yb....", "...HwhH...", "..HwhhhH..", ".HhhhhhHHK", ".KHHHHHHKK"],  # 거칠: 작은 금 꼭지를 단 쇠투구
    "guard": ["...KKKK...", "..KhKKKK..", ".KhKKKKKK.", ".yyyyyyyyK"],  # 해루: 노란 띠를 두른 호위의 검은 두건
    "sedge": ["..........", "..........", "..........", ".QQQQQQQQ."],  # 사오: 머리만. 삿갓은 HATS가 덮는다
    "chaek": [".KKK......", ".KhKKKK...", "..KhKKKKK.", ".yyyyyyyy."],  # 국지: 뒤가 솟은 책(幘)
}
# 머리보다 넓은 쓰개: 머리를 그린 뒤 왼쪽으로 2칸 넓게 덮는다(삿갓)
HATS = {
    "sedge": [".......ww.....", ".....wwssb....", "...wwssssbbb..", ".wwssssssbbbb.", "ssbsbsbsbbBBBB"],
}
# 머리 위에 더하는 작은 것: (x, y, 색). 머리 왼쪽 위(7, 2)에서 센다
EXTRA = {
    "gaya": [(2, 8, "y")],  # 귀고리
    "topknot": [(-1, 7, "w"), (-1, 8, "h"), (0, 8, "w"), (0, 9, "h"), (0, 10, "b"), (1, 10, "B")],  # 어깨 너머 화살 깃
    "guard": [(0, 4, "K"), (-1, 5, "K"), (-1, 6, "K"), (-1, 7, "K"), (-1, 8, "y"), (-1, 9, "b")],  # 뒤로 늘인 술
}
FLOWER = ["y.y", "yyy", ".b."]  # 관 앞에 꽂은 금꽃 하나(양옆에 두면 뿔처럼 읽힌다)
SHOE = ["Hhh.", "KKKH"]  # 검은 가죽신: 윗면에 밝은 테를 둬 그림자와 갈린다
HEEL = [".hH", "KKK"]  # 뒷모습, 디딘 발: 뒤꿈치
SOLE = [".KK", "hhH"]  # 뒷모습, 들린 발: 밝은 신바닥이 보여 걸음이 읽힌다


def head_front(look):
    top = TOP[look["head"]]; face = list(FACE)
    if look["head"] == "hood":  # 두건이 귀와 뒷머리를 덮는다
        face = [r.replace("Q", "n") for r in face]; face[0] = ".nnbssss.."; face[5] = "....bbn..."
    if look.get("beard"): face[3:3 + 3] = BEARD[look["beard"]][:3]
    rows = top + face
    if look.get("beard") and len(BEARD[look["beard"]]) > 3: rows = rows + [BEARD[look["beard"]][3]]
    return rows


def head_back(look):
    """뒷모습: 얼굴 대신 뒷머리(또는 쓰개 뒤), 오른쪽 끝에 귀와 볼 한 줄, 아래에 목덜미"""
    top = TOP[look["head"]]; hair = "n" if look["head"] == "hood" else "Q"
    rows = []
    for i, r in enumerate(FACE):
        cells = [hair if c != "." else "." for c in r]
        last = max(j for j, c in enumerate(r) if c != ".")
        if i in (1, 2): cells[last] = "s"; cells[last - 1] = "b"  # 귀와 볼
        if i == 5: cells = ["." if c == "." else "b" for c in r]  # 목덜미
        if i == 0 and look["head"] in ("band", "crown", "cap", "tufts"): cells[3] = "h"  # 뒷머리 윤기
        rows.append("".join(cells))
    if look["head"] == "bun": rows[0] = ".QQyQQQQ.."; rows[1] = ".QQQQQQbs."  # 뒤통수의 쪽과 비녀
    if look["head"] in ("helm", "iron", "gaya"): rows[0:3] = [".HHHHHHH..", ".KHHHHHbs.", ".HHHHHHbs."]  # 투구의 목가리개
    return [r.replace("w", "h") for r in top] + rows


# 사람마다의 모습. robe: 옷(밝은 면~그늘 다섯 단계 또는 세 글자), sleeve: 소매(없으면 robe), trouser: 바지, hair: 머리카락 색,
# head: TOP의 쓰개, beard: BEARD, cape: 망토, armor: 몸판에 미늘(쇠비늘)을 덮음, long: 발목까지 오는 긴 옷,
# hold: 손에 든 것, wide: 몸통 폭 더함, k: 키 비율, stoop: 구부정함, belt: 띠 색, plume: 투구 술 색, band: 머리띠 색
PURPLE = ["Rn", "RnRR", "R", "R", "RRRN"]  # R의 밝은 면에 n을 섞어 자주로 보이게 한다
LOOKS = {
    "geunchogo": dict(robe=PURPLE, trouser="nNN", hair="K", head="crown", beard="short", cape="cnN", flower=True),
    "geungusu": dict(robe="rRR", trouser="BBK", hair="K", head="cap", armor="hHK", hold="spear", belt="y"),
    "makgohae": dict(robe="HBK", trouser="BBK", hair="h", head="helm", plume="w", beard="long", armor="hHK", wide=1, belt="b"),
    "goheung": dict(robe="whH", trouser="hHB", hair="K", head="gauze", beard="thin", long=True, hold="slips", belt="R"),
    "sagi": dict(robe="bBK", trouser="HBK", hair="K", head="band", band="H", beard="stubble", stoop=True, belt="H", hold="whip"),
    "sagwan": dict(robe="nNN", sleeve="nNN", trouser="NNK", hair="K", head="hood", long=True, hold="scroll", belt="c"),
    "merchant": dict(robe="ybB", trouser="bBK", hair="K", head="wrap", band="b", beard="mustache", wide=1, belt="B"),
    "old_soldier": dict(robe="bBK", trouser="HBK", hair="H", head="leather", beard="stubble", armor="sbB", hold="spear", stoop=True, belt="H"),
    "man": dict(robe="shb", trouser="hHB", hair="K", head="band", band="w", belt="b"),
    "woman": dict(robe="whH", trouser="lgG", hair="K", head="bun", beard="lips", long=True, skirt="lgG", belt="r"),
    "elder": dict(robe="hHB", trouser="HBK", hair="w", head="band", band="b", beard="long", long=True, stoop=True, hold="cane", belt="H"),
    "child": dict(robe="ysb", trouser="hHB", hair="K", head="tufts", k=.72, belt="r"),
    "soldier": dict(robe="ybB", trouser="HBK", hair="K", head="helm", plume="y", armor="hHK", hold="spear", belt="B"),
    "myeongrimu": dict(robe="rRR", trouser="RRK", hair="K", head="helm", plume="r", beard="short", armor="hHK", cape="rRR", cape_dk="RRK", wide=1, belt="y"),
    "jinjeong": dict(robe=PURPLE, trouser="nNN", hair="K", head="silver", beard="thin", long=True, wide=1, belt="y"),
    "refugee_m": dict(robe="sbB", trouser="HBK", hair="K", head="band", band="H", beard="stubble", stoop=True, belt="H", patch="H", bundle="hHB"),
    "refugee_f": dict(robe="hHB", trouser="HBK", hair="K", head="kerchief", beard="lips", long=True, skirt="bBK", stoop=True, belt="B", patch="b", bundle="sbB"),
    "gogugwon": dict(robe="rRR", trouser="RRK", hair="K", head="white_crown", beard="long", cape="rRR", cape_dk="RRK", wide=1, belt="y"),
    "goguryeo_soldier": dict(robe="rRR", trouser="HBK", hair="K", head="feather", armor="rRK", hold="spear", belt="B"),
    "aji": dict(robe="lgG", trouser="bBK", hair="K", head="topknot", hold="bow", belt="y"),
    "mongnageunja": dict(robe="ybB", trouser="HBK", hair="K", head="iron", beard="chinstrap", armor="hHK", hold="spear", wide=1, belt="y"),
    "geochil": dict(robe="nNN", trouser="NNK", hair="K", head="gaya", armor="cnN", hold="sword", wide=1, belt="y"),
    "haeru": dict(robe="ybB", trouser="BBK", hair="K", head="guard", armor="hHK", hold="sword", cape="bBK", cape_dk="KKK", belt="y"),
    "sao": dict(robe="sbB", trouser="hHB", hair="K", head="sedge", beard="goatee", hold="bow", belt="y"),
    "gukji": dict(robe="whH", trouser="hHB", hair="K", head="chaek", long=True, hold="slips", belt="b"),
}


def draw(look, facing, f):
    """몸을 사선으로 튼다: 가까운 어깨와 소매(왼쪽)는 넓게, 먼 쪽(오른쪽)은 좁게 몸 뒤로 숨는다.
    머리는 작게, 몸통은 가늘게, 다리는 옷 밑으로 길게 보인다. 두 프레임은 두 다리가 번갈아 나간 보폭이다"""
    back = facing[0] == "u"
    d = Doll(facing[1] == "l", look.get("k", 1.0))
    robe = look["robe"]; sleeve = look.get("sleeve", robe); wd = look.get("wide", 0)
    rm = {"Q": look["hair"], "P": look.get("plume", look.get("band", "b"))}
    sw = 1 if f else -1  # 소매와 망토 자락이 걸음에 따라 흔들린다
    hx, hy = (1, 1) if look.get("stoop") else (0, 0)  # 구부정하면 머리가 앞으로 숙는다
    # 다리: (엉덩이, 발목)을 프레임마다 정한다. 앞모습은 오른쪽 아래로, 뒷모습은 오른쪽 위로 내딛는다
    if back:
        near, far = [(((10, 21), (8, 28)), ((12, 20), (14, 26))), (((10, 20), (10, 26)), ((12, 21), (13, 28)))][f]
    else:
        near, far = [(((12, 21), (14, 28)), ((10, 21), (8, 27))), (((10, 21), (7, 28)), ((12, 21), (13, 27)))][f]
    torso = [(9, 12), (14 + wd, 12), (15 + wd, 15), (15 + wd, 22), (13 + wd, 23), (9 - wd, 23), (8 - wd, 21), (8 - wd, 15)]
    if look.get("cape") and not back:  # 등 뒤 망토: 등이 왼쪽 위를 보므로 왼쪽으로 자락이 보인다
        d.part([("p", [(8, 11), (12, 11), (9, 14), (7, 19), (4 - sw, 23), (7, 24), (9, 23)])], look["cape"])
    tr = look["trouser"]
    for (hip, ank), cols in ((far, tr[1:] + "K"), (near, tr)):
        d.part([("l", [hip, ank], 3)], cols)
        if back: d.text(SOLE if ank[1] < 28 else HEEL, ank[0] - 1, ank[1])
        else: d.text(SHOE, ank[0] - 1, ank[1])
    if look.get("long"):  # 발목까지 오는 긴 옷(또는 치마): 걸음에 따라 밑단이 흔들린다
        sk = look.get("skirt", robe)
        d.part([("p", [(8 - wd, 18), (15 + wd, 18), (16 + wd + (sw if back else -sw), 27), (6 - wd + (sw if back else -sw), 27)])], sk)
        if not back: d.part([("l", [(12, 19), (13, 26)], 1)], sk[-1] * 3, None)  # 주름
    if look.get("patch"):  # 덧대어 기운 자국
        for x, y in (((10, 20), (11, 20), (10, 21), (13, 24), (14, 24), (14, 25))): d.dot(x, y, look["patch"])
    fs = [(14 + wd, 12), (16 + wd, 14), (17 + wd, 19), (17 + wd + sw, 21), (15 + wd + sw, 21), (14 + wd if back else 15 + wd, 16)]
    ns = [(9 - wd, 12), (7 - wd, 13), (4 - wd, 18), (4 - wd - sw, 22), (8 - wd - sw if back else 9 - wd - sw, 22), (9 - wd if back else 10 - wd, 16)]
    cuff = look.get("cuff", "yyy" if look.get("flower") else "hhh" if robe[0] != "w" else "HHH")
    hand = (ns[3][0] + 1, 22)
    if back:
        d.part([("p", fs)], sleeve)
        body(d, look, torso, back)
        d.part([("p", ns)], sleeve)
        for q in (fs, ns): d.part([("l", [q[3], q[4]], 1)], cuff, None)
        if look.get("cape"):  # 망토가 등을 덮는다. 가까운 쪽 소매는 옆으로 드러난다. 밑단은 걸음에 따라 흔들린다
            d.part([("p", [(8, 11), (14, 11), (16, 14), (16 + sw, 22), (12, 24), (7 - sw, 22), (7, 14)])], look["cape"])
            for a, b in (((10, 14), (9, 21)), ((12, 14), (12, 23)), ((15, 14), (15, 21))): d.part([("l", [a, b], 1)], look.get("cape_dk", "NNN"), None)
            d.part([("l", [(8, 12), (14, 12)], 1)], "yyy", None)
        else:  # 등 가운데 솔기, 띠 매듭과 늘어진 끈
            d.part([("l", [(11, 13), (11, 17)], 1)], robe[-1] * 3, None)
            if not look.get("armor"): d.text([look.get("belt", "b") * 2, "." + look.get("belt", "b")], 11, 17)
        if look.get("bundle"): bundle(d, look["bundle"], [(7, 12), (14, 12), (17, 15), (16, 19), (8, 20), (6, 16)], (11, 12))
        held(d, look, hand, back, f)
        d.text(head_back(look), 6 + hx, 2 + hy - (len(TOP[look["head"]]) - 4), rm)
        topping(d, look, 6 + hx, 2 + hy)
    else:
        if look.get("bundle"): bundle(d, look["bundle"], [(3, 10), (8, 9), (10, 13), (8, 18), (3, 18), (1, 14)], (5, 9))
        d.part([("p", fs)], sleeve); d.part([("l", [fs[3], fs[4]], 1)], cuff, None)
        d.text(["s"], 16 + wd + sw, 22)
        body(d, look, torso, back)
        if look.get("cape"): d.part([("p", [(8, 11), (11, 11), (9, 14), (7, 14)])], look["cape"])  # 가까운 어깨에 걸친 망토
        if look.get("bundle"): d.part([("l", [(9, 13), (14, 18)], 1)], look["bundle"][-1] * 3, None)  # 가슴을 가로지른 멜끈
        d.part([("p", ns)], sleeve); d.part([("l", [ns[3], ns[4]], 1)], cuff, None)
        d.text(["ss", "bs"], 5 - wd - sw, 22)
        held(d, look, hand, back, f)
        d.text(head_front(look), 7 + hx, 2 + hy - (len(TOP[look["head"]]) - 4), rm)
        topping(d, look, 7 + hx, 2 + hy)
    if look.get("flower"): d.text(FLOWER, (9 if back else 11) + hx, 0 + hy)
    return d.done()


def topping(d, look, x, y):
    """머리 위에 덮는 넓은 쓰개와 귀고리, 술"""
    head = look["head"]
    if head in HATS: d.text(HATS[head], x - 2, y - 1)
    for dx, dy, c in EXTRA.get(head, []): d.text([c], x + dx, y + dy)


def bundle(d, cols, pts, knot):
    """등에 진 봇짐과 매듭"""
    d.part([("p", pts)], cols)
    d.text([cols[0] + "." + cols[0], "." + cols[1] + "."], knot[0] - 1, knot[1] - 1)


def body(d, look, torso, back):
    """몸판: 앞섶이 가는 쪽으로 쏠리고 띠로 허리를 가늘게 졸라맨다. armor면 미늘을 덮는다"""
    d.part([("p", torso)], look["robe"])
    if look.get("armor"):  # 미늘 갑옷: 몸판 위쪽을 덮는 작은 쇠비늘 줄
        a = look["armor"]
        d.part([("p", [(9, 12), (14, 12), (15, 15), (15, 20), (8, 20), (8, 15)])], a)
        for y in (14, 16, 18):
            for x in range(8, 16):
                if (x + y // 2) % 2 == 0: d.dot(x, y, a[2])
    elif not back:
        d.part([("l", [(12, 12), (14, 15), (14, 22)], 1)], look["robe"][-1] * 3 if isinstance(look["robe"], str) else "NNN", None)  # 여민 깃 선
        d.part([("l", [(11, 12), (13, 14)], 1)], "www" if look["robe"][0] != "w" else "hhh", None)
    belt = look.get("belt", "w")
    d.part([("l", [(8, 17), (15, 17)], 1)], belt * 3, None)
    if not back: d.dot(13, 17, "y" if belt != "y" else "w")


def held(d, look, hand, back, f):
    """손에 든 것. 가까운 손(왼쪽)에 든다"""
    hold = look.get("hold"); x, y = hand
    if hold == "spear":  # 창: 손 위아래로 곧은 자루, 위에 쇠 날
        for yy in range(3, 29): d.dot(x, yy, "b")
        d.text(["w", "w", "h"], x, 0) if not back else d.text(["h", "h", "H"], x, 0)
    elif hold == "cane":  # 지팡이: 손잡이가 굽었다
        for yy in range(19, 29): d.dot(x - 1, yy, "b")
        d.dot(x, 18, "b"); d.dot(x - 1, 18, "B")
    elif hold == "slips" and not back:  # 죽간 묶음
        d.text(["yby", "yby", "yby", "BBB"], x - 1, y - 4)
    elif hold == "scroll":  # 두루마리와 붓
        d.text(["hww", "Hhh"] if not back else ["hh"], x - 1, y - 2)
        if not back: d.dot(x + 2, y - 4, "K"); d.dot(x + 2, y - 3, "b")
    elif hold == "bow":  # 짧은 활: 손에서 바깥으로 휜 활대. 시위를 긋지 않아야 방패로 읽히지 않는다
        for yy, dx in zip(range(14, 29), (0, -1, -2, -2, -3, -3, -3, -3, -3, -3, -3, -2, -2, -1, 0)):
            d.dot(x + dx, yy, "y" if yy in (21, 22) else "b")
    elif hold == "sword":  # 허리에 찬 고리자루 칼: 자루가 손 위, 칼집이 뒤로 내려간다
        d.dot(x, y - 4, "y"); d.dot(x - 1, y - 3, "y"); d.dot(x + 1, y - 3, "y"); d.dot(x, y - 2, "y")
        d.dot(x, y - 1, "B")
        for k in range(1, 7): d.dot(x - (k + 1) // 3, y + k, "H" if k < 6 else "y")
    elif hold == "whip" and not back:  # 말채찍
        d.dot(x, y + 1, "B"); d.dot(x - 1, y + 2, "B"); d.dot(x - 1, y + 3, "H"); d.dot(x - 2, y + 4, "H")


# 막사 의자에 앉은 모습: 이름 → LOOKS의 사람. dl 한 방향뿐이라 어느 방향, 어느 프레임을 청해도 같은 그림이다
SEATED = {"geunchogo_seated": "geunchogo", "gogugwon_seated": "gogugwon"}


def seated(look):
    """의자에 앉은 dl 모습. draw()의 dr 앞모습 좌표를 뒤집어 그린다. 윗몸은 3px 낮고, 허벅지가 앞(왼쪽 아래)으로
    나온 뒤 정강이가 바닥으로 내려간다. 몸판은 옷 색, 띠, 머리는 선 모습 그대로다. 갑옷과 든 것은 없다"""
    d = Doll(True)
    robe = look["robe"]; sleeve = look.get("sleeve", robe); wd = look.get("wide", 0); tr = look["trouser"]
    rm = {"Q": look["hair"], "P": look.get("plume", look.get("band", "b"))}
    dark = robe[-1] * 3 if isinstance(robe, str) else "NNN"
    if look.get("cape"):  # 의자 옆으로 흘러내린 망토
        d.part([("p", [(8, 14), (12, 14), (9, 18), (8, 26), (4, 27), (6, 20)])], look["cape"])
    d.part([("l", [(13, 22), (18, 23), (18, 27)], 3)], tr[1:] + "K")  # 먼 다리
    d.text(SHOE, 17, 27)
    torso = [(9, 15), (14 + wd, 15), (15 + wd, 18), (15 + wd, 22), (13 + wd, 24), (9 - wd, 24), (8 - wd, 22), (8 - wd, 18)]
    fs = [(14 + wd, 15), (16 + wd, 17), (17 + wd, 20), (17 + wd, 22), (15 + wd, 22), (14 + wd, 19)]
    d.part([("p", fs)], sleeve); d.text(["s"], 16 + wd, 23)
    d.part([("p", torso)], robe)
    d.part([("l", [(12, 15), (14, 18), (14, 22)], 1)], dark, None)  # 여민 깃 선
    d.part([("l", [(11, 15), (13, 17)], 1)], "www" if robe[0] != "w" else "hhh", None)
    belt = look.get("belt", "w")
    d.part([("l", [(8, 20), (15, 20)], 1)], belt * 3, None)
    d.dot(13, 20, "y" if belt != "y" else "w")
    d.part([("l", [(11, 24), (15, 26), (15, 28)], 3)], tr)  # 가까운 다리
    d.part([("p", [(8 - wd, 21), (15 + wd, 21), (19, 23), (18, 25), (14, 26), (8, 24)])], robe)  # 무릎을 덮은 옷자락
    d.part([("l", [(13, 22), (17, 24)], 1)], dark, None)  # 두 무릎 사이 골
    d.text(SHOE, 14, 28)
    ns = [(9 - wd, 15), (7 - wd, 16), (5 - wd, 20), (7 - wd, 23), (10, 23), (10 - wd, 19)]
    d.part([("p", ns)], sleeve)
    cuff = look.get("cuff", "yyy" if look.get("flower") else "hhh")
    d.part([("l", [(10, 21), (10, 23)], 1)], cuff, None)
    d.text(["ss", "bs"], 11, 22)
    if look.get("cape"): d.part([("p", [(8, 14), (11, 14), (9, 17), (7, 17)])], look["cape"])
    d.text(head_front(look), 7, 5 - (len(TOP[look["head"]]) - 4), rm)
    if look.get("flower"): d.text(FLOWER, 11, 3)
    return d.done()


def person(who, facing, frame):
    assert facing in ("dr", "dl", "ur", "ul") and frame in (0, 1)
    if who in SEATED: return seated(LOOKS[SEATED[who]])
    return draw(LOOKS[who], facing, frame)
