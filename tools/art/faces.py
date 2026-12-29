# 대화창 얼굴 64×80. 16색 MIX만 쓰고 바탕은 비운다(대화창 바탕이 비친다).
# 얼굴은 오른쪽(대화 글 쪽)을 보는 4분의 3 옆얼굴이다. 원작, 사극, 표준영정을 따라 그리지 않는다.
from PIL import Image, ImageDraw

from kit import paint, rim, shade
from palette import MIX

W, H = 64, 80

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
.....BBKKKKKKKKKKB.....
...BKKHKKKKKKKKHKKKB...
..BKKKB.bbbbbbb..BKKKB.
..BKK...bRRRRRb...BKKB.
...BK...bbbsbbb....KB..
.........BKKKKB........
.........KKHKKKB.......
..........KHKHK........
..........BKKHK........
...........BKK.........
............K..........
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
    fill(im, [(36, 50), (41, 50), (41, 60), (37, 58)], "b")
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
    shade(im, [("p", [(20, 27), (27, 27), (27, 34), (25, 39), (23, 35), (21, 32)])], "HKK", "K")  # 옆머리
    # 관: 둥글고 높은 검은 비단 관, 이마 위에 짙은 테
    shade(im, [("p", [(21, 28), (21, 15), (25, 8), (32, 5), (40, 6), (45, 11), (47, 18), (47, 28)])], ["H", "HK", "K", "K", "K"], "K", reach=6)
    gauze(im, (21, 5, 48, 25))
    fill(im, [(20, 25), (48, 24), (48, 28), (20, 29)], "K")
    ImageDraw.Draw(im).line((21, 25, 47, 24), fill=MIX["H"] + (255,))
    # 금꽃 둘: 관의 앞 양옆에 꽂는다. 가까운 쪽(오른쪽)이 앞에 온다
    paint(im, FLOWER, 17, 6); paint(im, FLOWER, 41, 3)
    # 눈썹, 눈, 코, 입과 수염
    paint(im, ["bbbbbbb......bbbb"], 26, 33)  # 눈두덩 그늘
    paint(im, KING_EYES, 25, 31)
    paint(im, KING_NOSE, 36, 36)
    paint(im, KING_BEARD, 23, 45)
    return rim(im)


WHO = {"geunchogo": king}


def face(who):
    im = WHO[who]()
    assert im.size == (W, H)
    return im
