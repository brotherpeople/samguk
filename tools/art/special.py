# 새 병종: 철퇴 역사, 나라 전용(박사, 범 부대, 나무 사자), 공용(치중대, 고취대, 승려), 적(도적, 의적, 왜 해적, 투석병, 첩자 승려)
from kit import Cv
from nations import headx, TUNIC
from units import HEAD_S, TORSO, LEGS, RIDER

BALD = ["....bssssb..",
        "...bswwsssb.",
        "...swwssssbb",
        "..bsssssssbb",
        "..bsKKssKKsb",
        "..bssKssKssb",
        "..bbssssssbb",
        "...KssssbssK",
        "...KKKRRKKKK",
        "...KKKKKKKKK",
        "....KKKKKKK.",
        ".....KKKKK.."]
MONK = BALD[:7] + ["...bssssbsb.", "....bsRRsb..", ".....bssb..."]
SKIN = {"q": "s", "r": "s", "R": "b", "h": "s", "w": "s", "H": "b", "y": "B"}
ROBE = {"h": "h", "w": "w", "H": "H", "y": "y"}

def body(c, f, head, trm=None, lrm=None, legs=True):
    b = f + 1; lg = LEGS[f].split(); lg.pop(1); tor = list(TORSO); tor.pop(3)
    if legs: c.text(lg, 6, 22, lrm)
    c.text(tor, 6, 13+b, trm); c.text(head, 6, b+1); c.shadow()
    return b

def robe(c, f, cols, trim="y"):
    """발까지 내려오는 긴 옷"""
    b = f + 1
    c.part([("p", [(10, 13+b), (20, 13+b), (24, 29), (6, 29)])], cols)
    c.line((15, 14+b), (15, 28), trim); c.line((10, 20+b), (21, 20+b), trim)
    c.shadow(); return b

def mace(f, mirror=False):  # 철퇴 역사: 웃통 벗은 대머리 장사, 사슬 철퇴
    c = Cv("srR", mirror=mirror); b = body(c, f, BALD, SKIN)
    ball = (25, 6) if f == 0 else (26, 11)
    c.part([("l", [(21, 18+b), (23, 13+b)], 3)], "ssb")                 # 팔
    c.part([("l", [(22, 14+b), (24, 9+b)], 1.6)], "bbB")                # 자루
    for i in range(5):
        x = 24+(ball[0]-24)*i/4; y = 9+b+(ball[1]-9-b)*i/4; c.put(x, y, "h" if i % 2 else "H")
    c.disc(*ball, 2.6, "whH")
    for dx, dy in ((0, -4), (4, 0), (0, 4), (-4, 0), (3, -3), (3, 3)): c.put(ball[0]+dx*.9, ball[1]+dy*.9, "w")
    c.text(["ss", "sb"], 21, 17+b)
    return c.done("mace")

def scholar(f, mirror=False):  # 백제 박사: 검은 관모에 은꽃 장식, 펼친 죽간
    c = Cv("wyb", mirror=mirror); b = robe(c, f, "whH")
    hd = headx(HEAD_S, "band", 0); hd = [r.replace("q", "K").replace("r", "K").replace("R", "K") for r in hd]
    c.text(hd, 6, b+1)
    for x, y in ((13, b), (14, b), (12, b+1), (15, b+1)): c.put(x, y, "w")
    c.part([("p", [(7, 14+b), (11, 13+b), (12, 22+b), (6, 24+b)])], "whH")          # 소매
    c.part([("p", [(15, 15+b), (27, 14+b), (27, 21+b), (15, 22+b)])], "wwh")        # 죽간
    for x in range(17, 27, 2): c.line((x, 15+b), (x, 21+b), "b")
    c.line((15, 15+b), (15, 22+b), "B"); c.line((27, 14+b), (27, 21+b), "B")
    c.text(["ss", "sb"], 14, 17+b); c.text(["ss", "sb"], 24, 17+b)
    return c.done("scholar")

def tiger(f, mirror=False):  # 고구려 범 부대: 범을 탄 병사
    c = Cv("srR", mirror=mirror); h_ = f
    for y in range(29, 31):
        for x in range(3, 28): c.put(x, y, "K")
    c.part([("l", [(5, 19), (2, 15), (3, 10+f), (5, 8+f)], 2)], "ybB")             # 꼬리
    for p in ((2, 14), (3, 11+f)): c.put(*p, "K")
    lg = [[(8, 22), (7, 28)], [(19, 22), (21, 28)]] if f == 0 else [[(8, 22), (10, 28)], [(19, 22), (18, 28)]]
    fl = [[(11, 22), (12, 28)], [(22, 21), (24, 27)]] if f == 0 else [[(11, 22), (9, 28)], [(22, 21), (25, 28)]]
    for q in fl: c.part([("l", q, 2.6)], "bBB")
    c.part([("l", [(7, 19), (20, 18)], 9)], "ybB")
    for x in (8, 11, 14, 17): c.line((x, 15), (x+1, 18), "K"); c.line((x+1, 21), (x, 23), "K")
    for ex in (21, 27): c.disc(ex, 10+h_, 1.6, "ybB")                                   # 둥근 귀
    c.disc(24.5, 15+h_, 4.6, "ybB")
    c.text(["w...ww", "ww.www", ".wwww", "..ww"], 23, 16+h_)                              # 흰 뺨과 턱
    c.put(28, 16+h_, "K"); c.put(29, 16+h_, "K")                                          # 코
    c.put(23, 13+h_, "K"); c.put(26, 13+h_, "K"); c.put(27, 13+h_, "K")                   # 눈
    for x in (23, 25): c.line((x, 11+h_), (x, 12+h_), "K")                                # 이마 줄무늬
    c.put(25, 19+h_, "R")
    for q in lg: c.part([("l", q, 3)], "ybB")
    for q in lg + fl: x, y = q[1]; c.put(x, y, "w"); c.put(x+1, y, "w")
    c.part([("p", [(9, 14), (16, 14), (17, 19), (9, 19)])], "qrR"); c.line((9, 19), (17, 19), "y")
    rx, ry = 7, 1+f
    c.part([("l", [(12, 15), (15, 17)], 4.4)], "qrR"); c.part([("l", [(15, 18), (15, 21)], 2.6)], "bbB")
    c.text(headx(RIDER[:9], "cap", 1), rx, ry); c.text(RIDER[9:], rx, ry+9, TUNIC)
    c.spear((10, 24), (18, 6+f), (20, 1+f)); c.text(["ss", "sb"], 16, 11+f)
    return c.done("tiger")

def lion(f):  # 신라 나무 사자: 바퀴 달린 나무 짐승, 파란 깃발
    c = Cv("cnN")
    c.line((7, 15), (7, 3), "B"); c.part([("p", [(8, 3), (13, 5-f), (8, 8)])], "qrR")    # 깃발
    c.part([("l", [(4, 16), (2, 11), (4, 8)], 2.4)], "bBB")                          # 꼬리
    c.part([("p", [(4, 14), (21, 13), (22, 24), (4, 24)])], "ybB")
    for y in (17, 21): c.line((5, y), (20, y), "B")
    c.part([("p", [(6, 13), (16, 13), (16, 17), (6, 17)])], "qrR")                 # 등 천
    for x in (5, 9, 15, 19): c.part([("p", [(x, 23), (x+2, 23), (x+2, 26), (x, 26)])], "bBB")
    c.part([("p", [(2, 26), (27, 26), (27, 27), (2, 27)])], "hHH")
    for x in (6, 22): c.disc(x, 28.5, 1.8, "HHK"); c.put(x, 28 + (f and 1), "h")
    c.part([("p", [(15, 3), (26, 2), (30, 7), (30, 18), (26, 21), (15, 19), (14, 9)])], "BBR")   # 갈기
    for x, y in ((14, 4), (19, 1), (25, 1), (30, 4), (30, 13), (29, 19), (14, 15)): c.put(x, y, "B")
    c.part([("p", [(18, 5), (27, 5), (29, 9), (29, 16), (25, 19), (18, 17)])], "ybb")
    c.text(["ww.ww", "wK.Kw"], 21, 8)
    c.text(["RRRRRR", "wrrrrw", "RRRRRR"] if f else ["RRRRRR", "wRRRRw"], 22, 13)
    return c.done("lion")

def cart(f):  # 치중대: 소가 끄는 짐수레
    c = Cv("wyb"); c.shadow(2, 29)
    c.part([("p", [(2, 9), (15, 9), (15, 21), (2, 21)])], "hHB")
    c.part([("l", [(4, 8), (7, 8)], 4), ("l", [(9, 7), (13, 8)], 5)], "wwh")      # 짐 자루
    c.part([("p", [(3, 11), (14, 11), (14, 14), (3, 14)])], "qrR")
    c.line((15, 18), (21, 16), "B")
    c.disc(8, 23, 5, "bBB"); c.disc(8, 23, 2.2, "HHB")
    for a, z in (((8, 18), (8, 28)), ((3, 23), (13, 23))) if f == 0 else (((4, 19), (12, 27)), ((12, 19), (4, 27))): c.line(a, z, "B")
    c.put(8, 23, "y")
    lg = [[(17, 22), (16, 28)], [(25, 22), (26, 28)]] if f == 0 else [[(17, 22), (18, 28)], [(25, 22), (24, 28)]]
    c.part([("l", [(18, 19), (25, 19)], 8)], "bBB")
    for q in lg: c.part([("l", q, 2.6)], "bBB"); c.put(q[1][0], q[1][1], "K")
    c.part([("p", [(24, 13+f), (29, 14+f), (30, 20+f), (26, 21+f), (23, 18)])], "bBB")
    c.text(["w..w", "ww.ww"], 23, 11+f); c.put(27, 16+f, "K"); c.text(["hh", "hh"], 28, 19+f)
    c.line((21, 15), (23, 16), "y")
    return c.done("cart")

def drum(f):  # 고취대: 뿔나팔 부는 북잡이
    c = Cv("wyb"); b = body(c, f, headx(HEAD_S, "helm", 0), TUNIC, TUNIC)
    c.part([("l", [(16, 9+b), (21, 7+b), (25, 4+b)], 1.6), ("l", [(25, 4+b), (28, 1+b)], 2.8)], "wyb")   # 뿔나팔
    c.text(["ss", "sb"], 18, 8+b)
    c.part([("p", [(2, 16+b), (12, 16+b), (12, 25+b), (2, 25+b)])], "rrR")        # 북
    c.part([("l", [(2, 16+b), (2, 25+b)], 3)], "wwh"); c.line((3, 17+b), (11, 17+b), "y"); c.line((3, 24+b), (11, 24+b), "y")
    for x in (5, 8, 11): c.put(x, 20+b, "y")
    st = [(14, 12+b), (18, 6+b)] if f == 0 else [(12, 15+b), (6, 13+b)]
    c.part([("l", st, 1.4)], "bbB"); c.put(*st[1], "w")
    return c.done("drum")

def monk(f, spy=False):  # 승려 / 첩자 승려(삿갓, 바둑판)
    c = Cv("srR" if spy else "rRR"); b = robe(c, f, "HBK" if spy else "hHB", "r" if not spy else "B")
    c.part([("p", [(10, 14+b), (14, 13+b), (21, 24), (17, 25)])], "qrR")               # 가사
    c.text(MONK, 6, b+1)
    if spy:
        c.part([("p", [(4, 6+b), (14, b), (24, 6+b), (14, 5+b)])], "ybB")             # 삿갓
        c.part([("p", [(13, 16+b), (24, 15+b), (25, 21+b), (13, 22+b)])], "ybB")      # 바둑판
        for x in (15, 18, 21): c.line((x, 16+b), (x, 21+b), "B")
        for y in (17, 19): c.line((14, y+b), (24, y+b), "B")
        for x, y, k in ((15, 17, "w"), (18, 19, "K"), (21, 17, "K"), (21, 19, "w")): c.put(x, y+b, k)
        c.text(["ss", "sb"], 12, 18+b)
    else:
        c.line((24, 3), (22, 29), "b"); c.disc(24, 3, 1.8, "yyB"); c.put(24, 3, "K")
        for p in ((22, 5), (26, 5)): c.put(*p, "y")
        c.text(["ss", "sb"], 22, 15+b)
        for i in range(4): c.put(17+i, 17+b+(i % 2), "B")
    return c.done("spy" if spy else "monk")

def bandit(f, hero=False):  # 도적(몽둥이) / 의적(초록 옷, 복면, 칼)
    cl = "glG" if hero else "hHB"; c = Cv(cl)
    trm = {"h": cl[1], "w": cl[0], "H": cl[2], "y": "B"}
    hd = headx(HEAD_S, "band", 0)
    hd = [r.replace("q", "x").replace("r", "x").replace("R", "R") for r in hd]
    if hero: hd = hd[:8] + [r.replace("s", "G").replace("b", "G").replace("K", "G").replace("w", "g") for r in hd[8:]]
    else: hd = hd[:9] + [r.replace("s", "K").replace("b", "K") for r in hd[9:]]
    b = body(c, f, hd, trm, {"h": "H", "w": "h"})
    if hero:
        c.part([("p", [(21, 13+b), (27, 4+b), (30, b), (28, 6+b), (24, 15+b)])], "wwh"); c.line((23, 13+b), (29, 2+b), "h"); c.put(30, b, "w")
        c.part([("l", [(21, 12+b), (25, 16+b)], 1.5)], "yyb"); c.text(["ss", "sb"], 20, 16+b)
    else:
        c.part([("l", [(20, 18+b), (25, 8+b)], 2.2), ("l", [(25, 8+b), (27, 3+b)], 3.6)], "bBB")
        for p in ((26, 4+b), (28, 5+b), (25, 6+b)): c.put(*p, "h")
        c.text(["ss", "sb"], 20, 16+b)
    return c.done("hero" if hero else "bandit")

def wa(f):  # 왜 해적: 충각부주 투구, 띠 판갑, 흰 바지에 무릎 끈, 곧은 칼
    c = Cv("whH"); iron = {"h": "h", "w": "w", "H": "K", "y": "H", "R": "K"}
    hd = [r.replace("y", "H").replace("R", "K") for r in HEAD_S]
    trm = {"q": "h", "r": "H", "R": "K", "h": "H", "w": "h", "H": "K", "y": "B"}
    b = body(c, f, hd, trm, {"y": "r", "h": "w", "H": "h"})
    c.text(["KHHK", "KKK"], 17, b+5); c.line((9, b+6), (13, b+6), "h")              # 앞으로 튀어나온 챙
    for y in (16, 19): c.line((9, y+b), (18, y+b), "K")
    c.part([("l", [(21, 18+b), (29, 9+b)], 1.6)], "wwh"); c.part([("l", [(19, 19+b), (21, 17+b)], 2)], "BBK")
    c.text(["ss", "sb"], 18, 18+b)
    return c.done("wa")

def sling(f):  # 투석병: 머리 위로 돌팔매를 돌린다
    c = Cv("srR"); b = body(c, f, headx(HEAD_S, "band", 1), TUNIC, TUNIC)
    hand = (21, 6+b); c.part([("l", [(20, 15+b), hand], 2.6)], "ssb")
    stone = (28, 3) if f == 0 else (24, 2)
    c.line(hand, stone, "h"); c.disc(*stone, 1.4, "HHK")
    c.part([("p", [(3, 20+b), (8, 19+b), (8, 25+b), (3, 25+b)])], "bBB")
    for p in ((4, 19+b), (6, 18+b)): c.put(*p, "h")
    return c.done("sling")
