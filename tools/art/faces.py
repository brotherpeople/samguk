# 대화창 얼굴 64×80. 16색 MIX만 쓰고 바탕은 비운다(대화창 바탕이 비친다).
# 얼굴은 오른쪽(대화 글 쪽)을 보는 4분의 3 옆얼굴이다. 원작, 사극, 표준영정을 따라 그리지 않는다.
from PIL import Image, ImageDraw

from kit import paint, rim, shade
from palette import MIX

W, H = 64, 80
PURPLE = ["Rn", "RnRR", "R", "R", "RRRN"]  # 조형의 자주 옷과 같다

# 근초고왕: 넓은 이마와 굵은 눈썹, 콧수염과 짧은 턱수염의 장년. 금꽃을 꽂은 검은 비단 관(오라관),
# 자주색 큰 소매 옷, 흰 속깃, 어깨에 두른 파란 망토
KING_EYES = """
.BBKKKKKB.....BKKKKB..
BKKKKKKKKB...BKKKKKKK.
......................
..BKKKKKB.....BKKKB...
.BwwKKwwbB...BwKKwbB..
..bbbbbbb.....bbbbb...
""".split()
KING_NOSE = """
ss....
ssb...
ssb...
.ssb..
.ssb..
.sssb.
.ssssb
bsssbbB
.BbbbB.
""".split()
KING_BEARD = """
......BHKKKKKKKHB......
....BHKKHBBBBHKKHB.....
...BKB..bbbbbbb..BKB...
...BB...bRRRRRb...BB...
........bbbsbbb........
.........BHKKHB........
.........HKKKKB........
..........HKHK.........
..........BKKB.........
...........BK..........
""".split()
FLOWER = """
....y....
....y....
...yyy...
...ywy...
..yywyb..
.y.ywyb.y
yb.yyyb.b
.ybyyyyb.
y.yybyb.b
.y.yybb.b
..yyybb..
...bbb...
....b....
""".split()


def fill(im, pts, c):
    """단색 다각형(그늘 덩어리 등)"""
    ImageDraw.Draw(im).polygon(pts, fill=MIX[c] + (255,))


def gauze(im, box):
    """관의 비단 그물무늬: 검정 위에 성긴 짙은 회색 사선 격자"""
    px = im.load(); x0, y0, x1, y1 = box
    for y in range(y0, y1):
        for x in range(x0, x1):
            if px[x, y] == MIX["K"] + (255,) and (x + y) % 6 == 0 and y % 2 == 0:
                px[x, y] = MIX["H"] + (255,)


def king():
    im = Image.new("RGBA", (W, H))
    # 망토(등 뒤)와 어깨의 자주 옷
    shade(im, [("p", [(2, 68), (12, 58), (52, 58), (62, 68), (63, 79), (0, 79)])], "cnN", reach=14)
    shade(im, [("p", [(8, 70), (18, 62), (46, 62), (56, 70), (58, 79), (6, 79)])], ["Rn", "RnRR", "R", "R", "RRRN"], "K", reach=14)
    # 어깨에 걸친 망토 자락과 주름
    shade(im, [("p", [(1, 68), (12, 58), (22, 60), (15, 70), (12, 79), (0, 79)])], "cnN", "K", reach=10)
    shade(im, [("p", [(44, 60), (52, 58), (62, 68), (63, 79), (55, 79), (51, 69)])], "nNN", "K", reach=10)
    for a, b in (((7, 66), (4, 78)), ((13, 64), (9, 78)), ((56, 66), (59, 78))):
        ImageDraw.Draw(im).line((a, b), fill=MIX["N"] + (255,))
    # 목
    shade(im, [("p", [(29, 48), (41, 48), (41, 62), (35, 66), (29, 62)])], ["s", "s", "sb", "b", "b"], reach=10)
    fill(im, [(38, 50), (41, 50), (41, 61), (38, 61)], "b")
    # 깃: 흰 속깃 위로 자주 겉깃이 왼쪽에서 오른쪽 아래로 여며진다
    shade(im, [("p", [(21, 62), (27, 60), (38, 73), (38, 79), (30, 79)])], "whh", "K")
    shade(im, [("p", [(45, 60), (40, 62), (36, 71), (38, 79), (44, 79)])], "whh", "K")
    shade(im, [("p", [(24, 63), (29, 62), (39, 74), (39, 79), (35, 79)])], ["Rn", "R", "R", "RN", "N"], "K")
    paint(im, ["yy.", "yyy", ".yb", "..b"], 29, 67)  # 망토 끈 매듭
    # 귀, 옆머리, 얼굴
    shade(im, [("e", (20, 35, 26, 46))], "sbB", "K")
    paint(im, [".b", "bB", "bs", "bB", ".b"], 22, 38)
    shade(im, [("p", [(23, 27), (45, 26), (47, 32), (47, 41), (45, 47), (40, 53), (33, 55), (27, 51), (24, 44), (23, 36)])],
          ["s", "s", "s", "s", "b"], "K", reach=24)
    fill(im, [(44, 31), (47, 33), (47, 41), (45, 47), (41, 52), (43, 45), (44, 39)], "b")  # 먼 쪽 볼의 그늘
    fill(im, [(26, 46), (29, 51), (33, 54), (28, 52)], "b")  # 턱선
    fill(im, [(28, 41), (31, 43), (28, 44)], "b")  # 광대 아래
    paint(im, ["b..", ".b.", ".b.", "..b"], 34, 43)  # 코 옆 주름
    paint(im, ["wws", "ws.", "s.."], 26, 27)  # 이마와 광대의 빛
    paint(im, ["ww", "w."], 28, 38)
    shade(im, [("p", [(21, 27), (27, 27), (26, 31), (24, 35), (22, 32)])], "HKK", "K")  # 옆머리
    # 관: 둥글고 높은 검은 비단 관, 이마 위에 짙은 테
    shade(im, [("p", [(21, 28), (21, 15), (25, 8), (32, 5), (40, 6), (45, 11), (47, 18), (47, 28)])], ["H", "HK", "K", "K", "K"], "K", reach=6)
    gauze(im, (21, 5, 48, 25))
    fill(im, [(20, 25), (48, 24), (48, 28), (20, 29)], "K")
    ImageDraw.Draw(im).line((21, 25, 47, 24), fill=MIX["H"] + (255,))
    # 금꽃: 관 앞쪽 가운데에 하나 꽂는다(양옆에 두면 뿔처럼 읽힌다)
    paint(im, FLOWER, 34, 0)
    # 눈썹, 눈, 코, 입과 수염
    paint(im, ["bbbbbbb......bbbb"], 26, 33)  # 눈두덩 그늘
    paint(im, KING_EYES, 25, 31)
    paint(im, KING_NOSE, 36, 36)
    paint(im, KING_BEARD, 23, 45)
    return rim(im)


# ---- 공용 얼굴 틀: 근초고왕 얼굴과 같은 자리(귀 20~26, 얼굴 23~47, 눈 31~36, 코 36~44, 입 45~)에 사람마다 다른 조각을 얹는다
EYES = {
    "young": ["..BKKKKK......BKKKKB..", ".BKKKKB.......BKKKK...", "......................",
              "..BKKKKKB.....BKKKB...", ".BwwKKwwB....BwKKwB...", "..bbbbbb......bbbb...."],
    "old": [".hhhhhhhB.....Bhhhhh..", "BHHHHHHHHB...BHHHHHHH.", "......................",
            ".bBKKKKKBb....BKKKBb..", "..BwKKKwb.....BwKKb...", ".b.bbbbb.b....bbbbb.b.", "...b..b........b..b..."],
    "narrow": ["..BKKKKKB.....BKKKB...", "......................", "......................",
               "..BBKKKKB.....BKKKB...", "...BwKKwb.....BKKb....", "....bbbb......bbb....."],
    "worried": [".....BKKKB...BKKB.....", "..BKKKB.......KKKB....", "......................",
                "..BKKKKKB.....BKKKB...", "..BwKKwwB....BwKKB....", "...bbbbb......bbbb...."],
    "smile": ["..BKKKKKB.....BKKKB...", "......................", "......................",
              "..BKKKKKB.....BKKKB...", ".BbbbbbbbB...BbbbbbB..", "..b....b.....b...b..."],
    "child": ["...bBBb........bBb....", "......................", "......................",
              "...BKKKB.......BKKB...", "..bKwKKb......bKwK....", "...bwwb........bw....."],
    "calm": ["..BKKKKKB.....BKKKB...", "......................", "......................",
             "..BKKKKKKB....BKKKKB..", "..bBwKKwbB....bBKKbB..", "...bbbbbb.....bbbbb..."],
    "lady": ["...bBKKBb.....bBKb....", "......................", "......................",
             "..KKKKKKB....KKKKKB...", "..BwKKKwB.....BwKKB...", "...bbbbb......bbbb...."],
    "heavy": [".BKKKKKKKB....BKKKKKB.", ".KB......B....K.....B.", "......................",
              ".BKKKKKKKB....BKKKKB..", "..bBwKKwbb....bBKKb...", "..bbbbbbb.....bbbbb..."],
    "stern": [".BBKKKKKB.....BKKKKB..", "BKKKKKKKKB...BKKKKKKK.", "......................",
              "..BKKKKKB.....BKKKB...", ".BwwKKwwbB...BwKKwbB..", "..bbbbbbb.....bbbbb..."],
    "plain": ["..BKKKKKB.....BKKKB...", "......................", "......................",
              "..BKKKKKB.....BKKKB...", ".BwwKKwwB....BwKKwB...", "..bbbbbb......bbbb...."],
    "squint": [".BBKKKKKB.....BKKKKB..", "BKKKKKKKKB...BKKKKKKK.", "......................",
               "..BKKKKKB.....BBBBB...", ".BwwKKwwbB...BbbbbbB..", "..bbbbbbb...b.bbbbb..."],
}
NOSE = {
    "tiny": ["s..", "sb.", "bB."],
    "button": ["s...", "sb..", ".sb.", "bsbB", ".BB."],
    "big": KING_NOSE,
    "long": ["s....", "sb...", "sb...", "sb...", ".sb..", ".sb..", ".ssb.", "bsssbB", ".BbbB."],
    "round": ["ss....", "ssb...", "ssb...", ".ssb..", "sssssb", "ssssssb", "bsssbbB", ".BbbbB."],
}
MOUTH = {  # 수염이 없는 입(23, 45 자리, 23칸 폭)
    "firm": ["......................", ".........bBBBBb........", "..........bbbb........."],
    "smile": ["......................", "........B.....B........", ".........bBBBb........."],
    "lips": ["......................", ".........brrrb.........", "..........bRb.........."],
    "small": ["......................", "..........bBBb.........", "...........bb.........."],
    "tiny": ["......................", "...........BB..........", "..........b..b........."],
    "grim": ["......................", "........bBBBBBB........", ".........b...b........."],
    "calm": ["......................", "..........BBBB.........", "......................"],
}
# 얼굴 윤곽: 왕의 각진 얼굴을 바탕으로 턱과 볼을 바꾼다
JAW = {
    "square": [(23, 27), (45, 26), (47, 32), (47, 41), (45, 47), (40, 53), (33, 55), (27, 51), (24, 44), (23, 36)],
    "broad": [(22, 27), (46, 26), (48, 32), (48, 42), (46, 49), (41, 55), (32, 57), (26, 52), (23, 45), (22, 36)],
    "narrow": [(24, 27), (44, 26), (46, 32), (46, 41), (44, 48), (39, 54), (34, 56), (28, 51), (25, 44), (24, 36)],
    "round": [(23, 28), (45, 27), (48, 33), (48, 43), (45, 50), (39, 55), (32, 55), (26, 51), (23, 45), (23, 36)],
    "soft": [(24, 27), (44, 26), (46, 32), (46, 41), (43, 48), (38, 52), (33, 53), (28, 50), (25, 44), (24, 36)],
    "child": [(21, 30), (46, 29), (49, 36), (49, 46), (46, 53), (40, 57), (33, 58), (26, 55), (22, 48), (21, 38)],
    "lady": [(24, 28), (44, 27), (46, 33), (46, 40), (43, 46), (38, 50), (34, 51), (29, 48), (25, 42), (24, 35)],
}


def beard(im, kind, hair):
    """수염: short(왕) 짧은 턱수염, long 가슴까지 내려오는 긴 수염(hair 색), thin 가는 콧수염과 염소수염, full 덥수룩한 검은 수염,
    stubble 턱의 거친 수염, mustache 작은 콧수염"""
    lit, mid, dk = {"w": "whH", "h": "hHK", "K": "HKK"}[hair]
    if kind == "short": paint(im, KING_BEARD, 23, 45)
    elif kind == "long":
        shade(im, [("p", [(27, 47), (33, 50), (40, 48), (45, 46), (44, 56), (40, 66), (35, 74), (31, 66), (27, 56)])], [lit, lit + mid, mid, mid + dk, dk], "K", reach=12)
        for a, b in (((32, 54), (33, 70)), ((37, 53), (36, 68)), ((41, 52), (39, 62))): ImageDraw.Draw(im).line((a, b), fill=MIX[dk] + (255,))
        paint(im, [f"...{mid}{lit}{lit}{lit}{mid}{lit}{lit}{lit}{mid}..", f"..{mid}{lit}{mid}B" + "BBB" + f"{mid}{lit}{mid}."], 27, 45)
    elif kind == "thin":
        paint(im, ["..........BKKKKB.......", ".........K.bbbb.K......", "........K........K.....", "..........bBBBb........"], 23, 45)
        for y in range(50, 62): paint(im, ["KK" if y < 58 else "K"], 34 + (y > 55), y)
    elif kind == "full":
        shade(im, [("p", [(25, 44), (29, 48), (36, 49), (44, 45), (46, 44), (45, 52), (40, 60), (34, 63), (28, 58), (24, 50)])], ["H", "HK", "K", "K", "K"], "K", reach=10)
        paint(im, [".......HKKKKKKKH.......", "....HKKKKBBBBKKKKH.....", "...KKK...brrrb...KKK..."], 22, 45)
        for x in (29, 33, 37, 41): ImageDraw.Draw(im).line((x, 52, x - 1, 59), fill=MIX["H"] + (255,))
    elif kind == "stubble":
        for y in range(44, 55):
            for x in range(24, 46):
                q = im.getpixel((x, y))
                if q[:3] in (MIX["s"], MIX["b"]) and (x * 7919 + y * 104729) % 11 < 3 and (y > 47 or x < 30): im.putpixel((x, y), MIX["H"] + (255,))
        paint(im, ["......................", ".........bBBBBb........"], 23, 45)
    elif kind == "mustache":
        paint(im, ["........BKKKKKKB.......", ".......K.bBBBBb.K......", "..........bbbb........."], 23, 45)


# 몸집: (어깨와 깃의 가로 비율, 아래로 내리는 픽셀). 여자는 어깨가 좁고 처지며, 아이는 머리에 비해 몸이 작다
BUILD = {"slim": (.86, -2), "child": (.72, 0)}


def body_pts(pts, L):
    k, dy = BUILD.get(L.get("build"), (1, 0))
    return [(round(33 + (x - 33) * k), min(79, y + dy)) for x, y in pts]


def clothes(im, L):
    """어깨와 깃: 옷 색, 망토, 미늘, 두건 자락"""
    robe = L["robe"]; d = ImageDraw.Draw(im)
    if L.get("cape"):
        shade(im, [("p", [(2, 68), (12, 58), (52, 58), (62, 68), (63, 79), (0, 79)])], L["cape"], reach=14)
    sh = [(8, 70), (18, 62), (46, 62), (56, 70), (58, 79), (6, 79)] if not L.get("wide") else [(4, 69), (16, 60), (48, 60), (60, 69), (62, 79), (2, 79)]
    shade(im, [("p", body_pts(sh, L))], robe, "K", reach=14)
    if L.get("cape"):
        shade(im, [("p", [(1, 68), (12, 58), (22, 60), (15, 70), (12, 79), (0, 79)])], L["cape"], "K", reach=10)
        shade(im, [("p", [(44, 60), (52, 58), (62, 68), (63, 79), (55, 79), (51, 69)])], L.get("cape_dk", "nNN"), "K", reach=10)
        for a, b in (((7, 66), (4, 78)), ((13, 64), (9, 78)), ((56, 66), (59, 78))): d.line((a, b), fill=MIX[L.get("cape_dk", "nNN")[-1]] + (255,))
    if L.get("armor"):  # 어깨를 덮는 미늘: 작은 쇠비늘을 엇갈린 줄로 엮는다
        a = L["armor"]; x0, x1 = (4, 62) if L.get("wide") else (8, 58)
        shade(im, [("p", [(x0, 70), (16, 61), (24, 62), (20, 79), (x0 - 2, 79)]), ("p", [(42, 62), (48, 61), (x1, 70), (x1 + 2, 79), (46, 79)])], a, "K", reach=10)
        px = im.load()
        for y in range(62, 80, 3):
            for x in range(0, 64):
                if px[x, y][3] and px[x, y][:3] in (MIX[a[0]], MIX[a[1]], MIX[a[2]]) and (x + (y // 3) * 2) % 4 == 0:
                    for k in range(3): px[x, min(79, y + k)] = MIX["K"] + (255,)
    # 목
    if L.get("build") in BUILD:  # 가는 목
        shade(im, [("p", [(30, 47), (39, 47), (39, 61), (35, 63), (30, 61)])], ["s", "s", "sb", "b", "b"], reach=10)
        fill(im, [(37, 49), (39, 49), (39, 60), (37, 60)], "b")
    else:
        shade(im, [("p", [(29, 48), (41, 48), (41, 62), (35, 66), (29, 62)])], ["s", "s", "sb", "b", "b"], reach=10)
        fill(im, [(38, 50), (41, 50), (41, 61), (38, 61)], "b")
    # 깃: 흰 속깃 위로 겉깃이 왼쪽에서 오른쪽 아래로 여며진다
    inner, outer = L.get("collar", ("whh", robe if isinstance(robe, list) else robe[1] + robe[1] + robe[2]))
    shade(im, [("p", body_pts([(21, 62), (27, 60), (38, 73), (38, 79), (30, 79)], L))], inner, "K")
    shade(im, [("p", body_pts([(45, 60), (40, 62), (36, 71), (38, 79), (44, 79)], L))], inner, "K")
    shade(im, [("p", body_pts([(24, 63), (29, 62), (39, 74), (39, 79), (35, 79)], L))], outer, "K")
    if L.get("hold") == "scroll":  # 사관: 가슴 앞에 펼친 두루마리와 붓
        shade(im, [("p", [(14, 70), (50, 67), (51, 75), (15, 78)])], "whh", "K")
        for x in range(20, 46, 4): d.line((x, 70 - (x - 14) // 12, x, 75 - (x - 14) // 12), fill=MIX["H"] + (255,))
        for x0, y0 in ((12, 69), (50, 66)): fill(im, [(x0, y0), (x0 + 3, y0), (x0 + 3, y0 + 10), (x0, y0 + 10)], "b")
        d.line((46, 60, 54, 68), fill=MIX["b"] + (255,), width=2); d.line((54, 68, 56, 71), fill=MIX["K"] + (255,), width=2)
    if L.get("cape"): paint(im, ["yy.", "yyy", ".yb", "..b"], 29, 67)  # 망토 끈 매듭
    if L.get("patch"):  # 해진 옷: 덧댄 천과 바늘땀, 터진 자리
        for x, y in ((12, 69), (48, 72)):
            fill(im, [(x, y), (x + 7, y - 1), (x + 8, y + 6), (x + 1, y + 7)], L["patch"])
            for k in range(0, 8, 2): d.point([(x + k, y - 1), (x + k + 1, y + 7)], fill=MIX["K"] + (255,))
        d.line((20, 74, 23, 79), fill=MIX["K"] + (255,))
    if L.get("bundle"):  # 봇짐을 멘 끈: 어깨에서 가슴을 가로지른다
        c = L["bundle"]
        shade(im, [("p", [(14, 62), (20, 60), (44, 79), (35, 79)])], c, "K", reach=6)
        paint(im, [f".{c[0]}{c[0]}{c[1]}.", f"{c[0]}{c[1]}{c[1]}{c[1]}{c[2]}", f".{c[2]}{c[1]}{c[2]}."], 24, 69)  # 가슴 앞 매듭


def headgear(im, L):
    kind = L["head"]; hair = L.get("hair", "K"); lit, mid, dk = {"w": "whH", "h": "hHK", "K": "HKK", "H": "hHK"}[hair]
    d = ImageDraw.Draw(im)
    if kind in ("crown", "cap", "silver", "gauze", "band", "tufts", "white_crown", "feather", "wrap", "leather"):  # 옆머리
        shade(im, [("p", [(21, 27), (27, 27), (26, 31), (24, 35), (22, 32)])], lit + mid + dk if hair != "K" else "HKK", "K")
    if kind == "crown":
        shade(im, [("p", [(21, 28), (21, 15), (25, 8), (32, 5), (40, 6), (45, 11), (47, 18), (47, 28)])], ["H", "HK", "K", "K", "K"], "K", reach=6)
        gauze(im, (21, 5, 48, 25)); fill(im, [(20, 25), (48, 24), (48, 28), (20, 29)], "K")
        d.line((21, 25, 47, 24), fill=MIX["H"] + (255,)); paint(im, FLOWER, 34, 0)
    elif kind == "white_crown":  # 고구려 왕의 흰 비단 관(백라관), 금테와 금 장식
        shade(im, [("p", [(21, 28), (21, 14), (24, 6), (31, 2), (39, 3), (45, 9), (47, 17), (47, 28)])], ["w", "w", "wh", "h", "H"], "K", reach=8)
        fill(im, [(20, 24), (48, 23), (48, 28), (20, 29)], "y"); d.line((20, 28, 48, 27), fill=MIX["b"] + (255,))
        for x in (25, 31, 37, 43): paint(im, ["w", "y"], x, 24)
        for y in (9, 14, 19): d.line((24, y + 2, 45, y), fill=MIX["h"] + (255,))
    elif kind == "cap":  # 태자: 금테를 두른 낮은 검은 관
        shade(im, [("p", [(21, 28), (22, 18), (27, 12), (35, 11), (42, 13), (46, 19), (47, 28)])], ["H", "HK", "K", "K", "K"], "K", reach=6)
        gauze(im, (21, 11, 48, 25)); fill(im, [(20, 24), (48, 23), (48, 28), (20, 29)], "y")
        d.line((20, 28, 48, 27), fill=MIX["b"] + (255,)); paint(im, ["yy", "bb"], 33, 9)
    elif kind == "silver":  # 벼슬아치: 검은 비단 관에 은꽃(좌평의 은화)
        shade(im, [("p", [(21, 28), (21, 17), (26, 10), (34, 8), (42, 10), (47, 17), (47, 28)])], ["H", "HK", "K", "K", "K"], "K", reach=6)
        gauze(im, (21, 9, 48, 25)); fill(im, [(20, 24), (48, 23), (48, 28), (20, 29)], "K")
        d.line((21, 24, 47, 23), fill=MIX["h"] + (255,))
        paint(im, ["....w....", ".h.www.h.", "wwwhwhwww", ".h..w..h.", "..w.w.w..", "...hwh...", "....h....", "....H...."], 32, 9)
    elif kind == "gauze":  # 박사: 위가 평평하고 높은 검은 사(紗) 관과 넓은 테
        shade(im, [("p", [(23, 28), (24, 4), (44, 3), (45, 28)])], ["H", "HK", "K", "K", "K"], "K", reach=6)
        gauze(im, (23, 3, 46, 25)); fill(im, [(19, 25), (49, 24), (49, 28), (19, 29)], "K")
        d.line((20, 25, 48, 24), fill=MIX["H"] + (255,))
    elif kind == "helm":  # 쇠투구: 이마 가리개, 볼과 목을 덮는 드림, 꼭대기의 술
        shade(im, [("p", [(17, 46), (17, 22), (22, 11), (32, 7), (41, 8), (47, 14), (49, 24), (49, 30), (44, 30), (40, 28), (26, 29), (24, 46)])], ["w", "h", "hH", "H", "HK"], "K", reach=10)
        for x in range(19, 48, 4): d.line((x, 12 if 24 < x < 42 else 16, x, 28), fill=MIX["H"] + (255,))
        fill(im, [(19, 27), (49, 26), (49, 30), (19, 31)], "K"); d.line((20, 27, 48, 26), fill=MIX["h"] + (255,))
        shade(im, [("p", [(30, 7), (33, 0), (37, 1), (38, 8)])], L.get("plume", "yyb"), "K")
    elif kind == "feather":  # 고구려: 꼭대기가 뾰족한 절풍에 새 깃 둘
        shade(im, [("p", [(21, 29), (23, 18), (34, 6), (45, 18), (47, 29)])], "rRR", "K", reach=8)
        for x0 in (27, 41):  # 깃은 관 앞에 꽂혀 밑동이 관 안에 든다
            shade(im, [("p", [(x0, 20), (x0 - 4, 0), (x0 - 1, 1), (x0 + 2, 19)])], "whH", "K")
        fill(im, [(20, 25), (48, 24), (48, 29), (20, 30)], "R"); d.line((20, 25, 48, 24), fill=MIX["y"] + (255,))
    elif kind == "hood":  # 사관의 두건: 머리를 감싸고 뒤로 자락이 늘어진 짙은 천. 얼굴과 턱은 드러난다
        shade(im, [("p", [(15, 50), (16, 34), (20, 27), (25, 29), (25, 46), (20, 54)])], "nNN", "K", reach=10)
        shade(im, [("p", [(20, 31), (20, 18), (26, 10), (35, 7), (43, 9), (48, 16), (49, 29), (44, 27), (34, 26), (25, 28)])], "cnN", "K", reach=8)
        fill(im, [(20, 27), (49, 25), (49, 30), (20, 32)], "N"); d.line((21, 27, 48, 25), fill=MIX["c"] + (255,))  # 이마에 접어 두른 단
        for a, b in (((27, 12), (24, 25)), ((36, 8), (36, 24)), ((18, 34), (19, 48))): d.line((a, b), fill=MIX["N"] + (255,))
    elif kind in ("bound", "kerchief"):  # 여자: 가운데 가르마, 관자놀이로 둥글게 내린 머리, 뒤통수 아래에 묶은 쪽과 비녀
        shade(im, [("e", (10, 30, 24, 43))], ["H", "HK", "K", "K", "K"], "K")
        shade(im, [("p", [(18, 34), (22, 30), (25, 31), (25, 50), (21, 48)])], "HKK", "K")  # 귀 뒤로 흘러내린 머리
        shade(im, [("p", [(22, 38), (21, 24), (24, 16), (31, 12), (38, 12), (44, 15), (47, 21), (48, 33), (45, 29), (40, 27), (35, 26), (30, 27), (26, 30), (24, 34)])], ["H", "HK", "K", "K", "K"], "K", reach=8)
        d.line((35, 13, 34, 23), fill=MIX["b"] + (255,))  # 가르마
        for a, b in (((31, 15), (26, 26)), ((40, 15), (45, 24))): d.line((a, b), fill=MIX["H"] + (255,))
        if kind == "bound":
            d.line((7, 34, 22, 38), fill=MIX["y"] + (255,)); paint(im, ["yw", "yy"], 5, 33)  # 비녀
            paint(im, ["r", "r", "r"], 15, 42)  # 댕기
        else:  # 피난길: 비녀 대신 빛바랜 베 수건을 덮어썼다
            shade(im, [("p", [(17, 30), (21, 18), (28, 11), (37, 10), (45, 14), (49, 23), (44, 22), (36, 19), (28, 21), (23, 27), (20, 36), (13, 41), (15, 33)])], "hHB", "K", reach=8)
            d.line((22, 26, 32, 14), fill=MIX["B"] + (255,))
            paint(im, ["K..", ".K.", "..K"], 46, 30)  # 흘러내린 머리카락
    elif kind in ("band", "tufts", "wrap", "leather"):
        # 머리카락 덩이
        top = [(21, 29), (21, 20), (25, 13), (32, 10), (40, 11), (45, 15), (47, 22), (47, 29)]
        shade(im, [("p", top)], ["H", "HK", "K", "K", "K"] if hair == "K" else [lit, lit + mid, mid, mid + dk, dk], "K", reach=8)
        if kind == "band":  # 상투와 머리띠
            shade(im, [("e", (28, 3, 37, 12))], ["H", "HK", "K", "K", "K"] if hair == "K" else [lit, lit, mid, dk, dk], "K")
            band = L.get("band", "w"); bl = {"w": "whh", "H": "hHK", "h": "hHH", "b": "sbB"}[band]
            shade(im, [("p", [(20, 23), (48, 22), (48, 27), (20, 28)])], bl, "K")
            if L.get("messy"): paint(im, ["K..K", ".K..K", "..K"], 40, 28)
        elif kind == "tufts":  # 아이: 양쪽에 동그랗게 묶은 머리
            for x0 in (21, 37): shade(im, [("e", (x0, 6, x0 + 10, 16))], ["H", "HK", "K", "K", "K"], "K")
            paint(im, ["rr", "rr"], 26, 15); paint(im, ["rr", "rr"], 37, 14)
        elif kind == "wrap":  # 상인: 머리를 감싼 누런 천, 뒤로 맨 매듭
            shade(im, [("p", [(20, 29), (20, 17), (25, 10), (33, 7), (42, 9), (47, 16), (48, 29)])], "ysb", "K", reach=8)
            for y in (14, 19, 24): d.line((22, y + 2, 47, y), fill=MIX["b"] + (255,))
            shade(im, [("p", [(17, 18), (22, 16), (22, 24), (14, 30)])], "ybB", "K")
        elif kind == "leather":  # 낡은 가죽 모자와 해진 테
            shade(im, [("p", [(20, 29), (21, 16), (27, 9), (35, 8), (43, 11), (47, 18), (48, 29)])], "sbB", "K", reach=8)
            fill(im, [(19, 25), (49, 24), (49, 29), (19, 30)], "B")
            for x in range(23, 47, 5): paint(im, ["H"], x, 26)
            d.line((26, 13, 31, 20), fill=MIX["B"] + (255,))


# 사람마다의 얼굴. robe: 옷(세 글자 또는 다섯 단계), jaw/eyes/nose/mouth: 위 표, beard: beard(), head: headgear()
FACE_LOOKS = {
    "geungusu": dict(robe="rRR", armor="hHK", jaw="narrow", eyes="young", nose="long", mouth="firm", head="cap", collar=("whh", "RRK"), ey=-1),
    "makgohae": dict(robe="HBK", armor="hHK", jaw="broad", eyes="old", nose="big", head="helm", hair="h", beard="long", wide=True, plume="wwh"),
    "goheung": dict(robe="whH", jaw="narrow", eyes="narrow", nose="long", head="gauze", beard="thin", collar=("whh", "KKK"), wrinkle=True, ex=1, cheek="gaunt"),
    "sagi": dict(robe="bBK", jaw="soft", eyes="worried", nose="button", mouth="small", head="band", band="H", messy=True, ey=1, cheek="gaunt", build="slim"),
    "sagwan": dict(robe="nNN", jaw="square", eyes="calm", nose="long", mouth="calm", head="hood", collar=("hhH", "NNK"), hold="scroll"),
    "merchant": dict(robe="ybB", jaw="round", eyes="smile", nose="round", head="wrap", beard="mustache", wide=True, cheek="ruddy"),
    "old_soldier": dict(robe="bBK", armor="sbB", jaw="square", eyes="squint", nose="big", head="leather", hair="H", beard="stubble", scar=True, wrinkle=True),
    "man": dict(robe="shb", jaw="broad", eyes="plain", nose="round", mouth="firm", head="band", band="w", ey=1),
    "woman": dict(robe="whH", jaw="lady", eyes="lady", nose="tiny", mouth="lips", head="bound", collar=("whh", "rRR"), build="slim", ey=1),
    "elder": dict(robe="hHB", jaw="narrow", eyes="old", nose="long", head="band", band="b", hair="w", beard="long", wrinkle=True),
    "child": dict(robe="ysb", jaw="child", eyes="child", nose="tiny", mouth="tiny", head="tufts", collar=("whh", "rRR"), build="child", cheek="child"),
    "gogugwon": dict(robe="rRR", jaw="broad", eyes="heavy", nose="big", head="white_crown", beard="full", collar=("whh", "KKK"), wrinkle=True),
    "goguryeo_soldier": dict(robe="rRR", armor="rRK", jaw="narrow", eyes="stern", nose="long", mouth="grim", head="feather", ey=1),
    "myeongrimu": dict(robe="rRR", armor="hHK", cape="rRR", cape_dk="RRK", jaw="square", eyes="stern", nose="big", mouth="grim", head="helm", plume="rrR", beard="mustache", wide=True, scar=True),
    "jinjeong": dict(robe=PURPLE, jaw="round", eyes="smile", nose="round", mouth="smile", head="silver", beard="thin", collar=("whh", "RRN"), wide=True, cheek="ruddy"),
    "refugee_m": dict(robe="sbB", jaw="narrow", eyes="worried", nose="long", mouth="grim", head="band", band="H", messy=True, beard="mustache", wrinkle=True, cheek="gaunt", ey=1, patch="H", bundle="hHB", collar=("hHH", "bBB")),
    "refugee_f": dict(robe="hHB", jaw="lady", eyes="worried", nose="tiny", mouth="small", head="kerchief", cheek="gaunt", build="slim", ey=1, patch="b", bundle="sbB", collar=("hhH", "BBK")),
}


def build(L):
    im = Image.new("RGBA", (W, H))
    clothes(im, L)
    jaw = JAW[L["jaw"]]
    if L["head"] != "hood":  # 귀(두건은 귀를 덮는다)
        ey = 37 if L["jaw"] == "child" else 35
        shade(im, [("e", (20, ey, 26, ey + 11))], "sbB", "K"); paint(im, [".b", "bB", "bs", "bB", ".b"], 22, ey + 3)
    shade(im, [("p", jaw)], ["s", "s", "s", "s", "b"], "K", reach=24)
    r = jaw[3][0]; fill(im, [(r - 3, 31), (r, 33), (r, 41), (r - 2, 47), (r - 6, 52), (r - 4, 45), (r - 3, 39)], "b")  # 먼 쪽 볼의 그늘
    fill(im, [(jaw[8][0] + 2, 46), (jaw[7][0] + 2, 51), (33, jaw[6][1] - 1), (jaw[7][0] + 1, 52)], "b")  # 턱선
    paint(im, ["wws", "ws.", "s.."], 26, 28 if L["jaw"] != "child" else 32)  # 이마와 광대의 빛
    if L.get("wrinkle"):  # 이마의 주름과 팔자 주름
        for y in (24, 27) if L["head"] in ("band",) else ():
            ImageDraw.Draw(im).line((28, y, 40, y - 1), fill=MIX["b"] + (255,))
        paint(im, ["b..", ".b.", ".b.", "..b", "..b"], 33, 43)
    headgear(im, L)
    ey = (31 if L["jaw"] != "child" else 35) + L.get("ey", 0); ex = 25 + L.get("ex", 0)
    if L["eyes"] != "child": paint(im, ["bbbbbbb......bbbb"], ex + 1, ey + 2)  # 눈두덩 그늘
    eyes = EYES[L["eyes"]]
    paint(im, [r.replace("h", "h" if L.get("hair") in ("w", "h") else "K").replace("H", "H" if L.get("hair") in ("w", "h") else "K") for r in eyes], ex, ey)
    nose = NOSE[L["nose"]]; paint(im, nose, 36 + L.get("ex", 0) // 2, (36 if L["jaw"] != "child" else 41))
    cheek = L.get("cheek")
    if cheek == "gaunt": paint(im, ["b...", "b...", ".b..", ".b.."], 28, 41); paint(im, ["b", "b", "b"], 44, 40)  # 홀쭉한 볼
    elif cheek == "ruddy": paint(im, ["r.r", ".r."], 27, 41); paint(im, ["r.", ".r"], 43, 41)  # 불그레한 볼
    elif cheek == "child": paint(im, ["r.r.", ".r.r"], 26, 45); paint(im, ["r.", ".r"], 44, 45)
    if L.get("scar"): ImageDraw.Draw(im).line((27, 37, 32, 46), fill=MIX["B"] + (255,)); ImageDraw.Draw(im).line((28, 37, 33, 46), fill=MIX["b"] + (255,))
    if "mouth" in L: paint(im, MOUTH[L["mouth"]], 23, (46 if L["jaw"] != "child" else 48))
    if "beard" in L: beard(im, L["beard"], {"H": "h"}.get(L.get("hair", "K"), L.get("hair", "K")) if L["beard"] == "long" else "K")
    return rim(im)


WHO = {"geunchogo": king} | {n: (lambda L=L: build(L)) for n, L in FACE_LOOKS.items()}


def face(who):
    im = WHO[who]()
    assert im.size == (W, H)
    return im
