# 대화창 테두리. 무늬는 백제의 연꽃무늬 수막새(네 귀)와 산수무늬 벽돌(위아래 띠)에서 새로 땄다.
# 옆 띠는 수막새 둘레의 구슬무늬. 바탕은 짙은 남색 N 한 색이라 글자가 잘 보인다.
import math

from PIL import Image, ImageDraw

from kit import paint, rim, shade
from palette import MIX

BAND = 7  # 띠 두께(바깥 선과 안쪽 금선 포함). 네 변이 같다
HT, LO = 5, 9  # 산수무늬 높이, 수막새 지름
U = 24  # 산수무늬 한 마디 폭

# 연꽃무늬 수막새 하나(9×9)를 극좌표로 그린다: 가운데 씨방과 연밥, 여덟 잎, 구슬을 박은 둘레 테
def lotus():
    im = Image.new("RGBA", (LO, LO)); px = im.load(); k_ = 14 / LO; o = (LO - 1) / 2
    for y in range(LO):
        for x in range(LO):
            dx, dy = x - o, y - o; r = math.hypot(dx, dy) * k_; a = math.atan2(dy, dx)
            if r > 7: continue
            lit = dx + dy < 0
            if r < 1.6: c = "y" if lit or (x + y) % 2 else "b"
            elif r < 2.4: c = "K"
            elif r < 5.2:
                k = (a / (math.pi / 4)) % 1  # 잎 하나 안에서의 자리 0..1
                if k < .1 or k > .9: c = "K"
                else: c = ("w" if lit else "h") if abs(k - .5) < .22 and r < 4.2 else "h" if lit else "H"
            elif r < 5.9: c = "K"
            else: c = "h" if lit else "H"
            px[x, y] = MIX[c] + (255,)
    return im


def hills():
    """산수무늬 벽돌에서 딴 한 마디(24×5): 둥근 봉우리가 겹치고, 가운데 봉우리에 나무"""
    im = Image.new("RGBA", (U, HT)); px = im.load()
    peaks = [(5, 3, 4.5), (13, 5, 5.5), (20, 3, 4)]
    for x in range(U):
        for cx, ht, rad in peaks:
            q = 1 - ((x - cx) / rad) ** 2
            if q <= 0: continue
            top = HT - round(ht * math.sqrt(q))
            for y in range(top, HT):
                band = (y - top) % 2 == 1 and abs(x - cx) < rad - 2 and (x + y) % 2  # 산 속 비늘 금
                c = "B" if y == top else "b" if band else ("w" if x < cx - 1 and y < top + 2 else "s") if x < cx else "b" if x - cx < 2 else "B"
                if px[x, y][3] == 0 or y >= top: px[x, y] = MIX[c] + (255,)
    for x, y in ((1, 0), (2, 1), (3, 0), (8, 1), (9, 0), (17, 0), (18, 1), (19, 0)):  # 구름 고리
        if px[x, y][3] == 0: px[x, y] = MIX["h"] + (255,)
    return im


PEARL = ["KhK", "hwH", "KHK"]


def dialog_frame(w, h):
    im = Image.new("RGBA", (w, h), MIX["N"] + (255,))
    d = ImageDraw.Draw(im)
    c = lambda k: MIX[k] + (255,)
    # 띠 바탕과 안팎 선: 바깥 검정, 띠 갈색, 안쪽 금선 한 줄과 검정 한 줄
    d.rectangle((0, 0, w - 1, h - 1), fill=c("B"))
    d.rectangle((BAND, BAND, w - 1 - BAND, h - 1 - BAND), fill=c("N"))
    d.rectangle((0, 0, w - 1, h - 1), outline=c("K"))
    d.rectangle((1, 1, w - 2, h - 2), outline=c("b"))
    d.rectangle((BAND - 1, BAND - 1, w - BAND, h - BAND), outline=c("y"))
    d.rectangle((BAND, BAND, w - 1 - BAND, h - 1 - BAND), outline=c("K"))
    # 위아래 띠: 산수무늬. 아래 띠는 반 마디 밀어 놓는다
    unit = hills()
    for y0, shift in ((1, 0), (h - 1 - HT, U // 2)):
        for x in range(LO - shift, w - LO, U):
            l = max(0, LO - x); r = min(U, w - LO - x)
            if r > l: im.alpha_composite(unit.crop((l, 0, r, HT)), (x + l, y0))
    # 옆 띠: 구슬무늬
    for y in range(LO + 2, h - LO - 4, 6):
        paint(im, PEARL, 2, y); paint(im, PEARL, w - 5, y)
    # 네 귀: 수막새
    tile = lotus()
    for x, y in ((0, 0), (w - LO, 0), (0, h - LO), (w - LO, h - LO)):
        im.alpha_composite(tile, (x, y))
    return im


DIALOG = (448, 108)  # 대화창 크기(장면 창 폭, 높이 108)


def plaque(glyph):
    """아이콘 32×32: 짙은 갈색 테의 남색 단추 위에 그림. glyph(im)이 가운데 24×24 안에 그린다"""
    im = Image.new("RGBA", (32, 32)); d = ImageDraw.Draw(im); c = lambda k: MIX[k] + (255,)
    d.rectangle((0, 0, 31, 31), fill=c("K")); d.rectangle((1, 1, 30, 30), fill=c("b")); d.rectangle((2, 2, 29, 29), fill=c("B"))
    d.line((1, 1, 30, 1), fill=c("s")); d.line((1, 1, 1, 30), fill=c("s"))
    d.rectangle((3, 3, 28, 28), fill=c("N"))
    glyph(im)
    return im


def g_officers(im):
    """장수: 술 달린 투구"""
    shade(im, [("p", [(8, 24), (8, 15), (11, 10), (16, 8), (21, 10), (24, 15), (24, 24), (20, 24), (20, 19), (12, 19), (12, 24)])], "whH", "K")
    shade(im, [("p", [(15, 8), (16, 4), (19, 5), (17, 9)])], "yyb", "K")
    paint(im, ["yyyyyyyyyyyyy"], 9, 17)


def g_items(im):
    """도구: 매듭 지은 보따리"""
    shade(im, [("e", (7, 11, 25, 26))], "ybB", "K")
    shade(im, [("p", [(13, 12), (16, 6), (19, 12)])], "ybB", "K")
    paint(im, ["rrrrr", ".rrr."], 14, 11)


def g_map(im):
    """지도: 펼친 종이에 산과 강"""
    shade(im, [("p", [(6, 8), (26, 8), (26, 25), (6, 25)])], "whh", "K")
    paint(im, ["...b......", "..bBb.....", ".bB.Bb.b..", "......bBb."], 9, 11)
    ImageDraw.Draw(im).line((9, 23, 13, 19, 18, 19, 23, 14), fill=MIX["n"] + (255,))
    for y in (8, 25): ImageDraw.Draw(im).line((5, y, 27, y), fill=MIX["b"] + (255,))


def g_func(im):
    """기능: 끈으로 엮은 죽간(차림표)"""
    for i in range(5):
        x = 7 + i * 4
        shade(im, [("p", [(x, 7), (x + 3, 7), (x + 3, 25), (x, 25)])], "ysb", "K")
    for y in (11, 21): ImageDraw.Draw(im).line((6, y, 26, y), fill=MIX["B"] + (255,))


def title():
    """아래 띠의 게임 제목 글씨: 글꼴로 뼈대를 찍고 굵게 해 금빛 면, 아래 그늘, 검은 테를 두른다"""
    from pathlib import Path
    from PIL import ImageFont
    font = ImageFont.truetype(str(Path(__file__).resolve().parents[2] / "game" / "assets" / "fonts" / "HBIOS-SYS.ttf"), 16)
    text = "삼국 · 백제편"
    m = Image.new("1", (160, 24)); d = ImageDraw.Draw(m); d.fontmode = "1"; d.text((3, 3), text, font=font, fill=1)
    g = m.load(); bold = lambda x, y: g[x, y] or (x > 0 and g[x - 1, y])
    im = Image.new("RGBA", m.size); q = im.load()
    for y in range(m.height):
        for x in range(m.width):
            if bold(x, y): q[x, y] = MIX["w" if y < 8 else "y" if y < 14 else "b"] + (255,)
            elif y > 0 and bold(x, y - 1): q[x, y] = MIX["B"] + (255,)  # 아래로 떨어지는 그늘
    im = rim(im)
    return im.crop(im.getbbox())


# 출구 화살표 16×16. 남서(왼쪽 아래)를 가리키는 그림 하나를 뒤집어 네 방향을 만든다
EXIT = ["................", "..........KKK...", ".........KyyyK..", "........KyyyyK..", ".......KyyyyK...",
        "..KK..KyyyyK....", "..KyKKyyyyK.....", "..KyyyyyyK......", "..KyyyyyK.......", "..KyyyyyK.......",
        "..KyyyyyyK......", "..KyyyyyyyK.....", "..KKKKKKKKK....."]


def exit_arrows():
    """바닥 출구 위에 띄우는 화살표. 이름의 방향은 조형이 보는 방향(dl, dr, ul, ur)과 같다"""
    dl = Image.new("RGBA", (16, 16))
    paint(dl, EXIT, 0, 1)
    lr, tb = Image.Transpose.FLIP_LEFT_RIGHT, Image.Transpose.FLIP_TOP_BOTTOM
    return {"exit_dl": dl, "exit_dr": dl.transpose(lr), "exit_ul": dl.transpose(tb), "exit_ur": dl.transpose(lr).transpose(tb)}


# 말하는 조형 머리 위의 ▼
MARKER = ["KKKKKKKKK", "KyyyyyyyK", "KKyyyyyKK", ".KKyyyKK.", "..KKyKK..", "...KKK..."]  # 검정이 대각선까지 두른다


def tail():
    """창 테두리에서 아래로 뻗는 꼬리 16×10. 위 두 줄은 테두리의 바깥 선을 덮고, 아래 8줄이 삼각형.
    검은 선, 금선, 창 바탕색으로 칠해 창이 조형 쪽으로 뻗은 것처럼 보인다"""
    im = Image.new("RGBA", (16, 10))
    for y in range(10):
        inset = max(y - 2, 0)
        for x in range(inset, 16 - inset):
            edge = x - inset if x < 8 else 15 - inset - x
            im.putpixel((x, y), MIX["K" if edge == 0 else "y" if edge == 1 else "N"] + (255,))
    return im


# 마우스 커서 32×32. 끝(화살표 촉, 집게손가락 끝)이 가리키는 점이다(view/cursors.gd의 HOTSPOTS)
ARROW = ["K", "KK", "KwK", "KwwK", "KwwwK", "KwwwwK", "KwwwwhK", "KwwwwwhK", "KwwwwwwhK", "KwwwwwwwhK",
         "KwwwwwwwwhK", "KwwwwwhHKKKK", "KwwwHwhK", "KwwHKwwhK", "KwHK.KwhK", "KHK..KwwhK", "KK....KwhK",
         "......KwhK", ".......KK"]
HAND = ["........KK", ".......KwhK", ".......KwhK", ".......KwhK", ".......KwhK", ".......KwhK",
        ".......KwhKKK", ".......KwhKwhKKK", ".......KwhKwhKwhKK", "..KKK..KwhKwhKwhKwhK", "..KwhK.KwwwwwwwhKwhK",
        "..KwwhKKwwwwwwwwwwhK", "...KwwhKwwwwwwwwwwhK", "....KwwwwwwwwwwwwwhK", ".....KwwwwwwwwwwwhK",
        "......KwwwwwwwwwwhK", "......KwwwwwwwwwhK", ".......KwwwwwwwwhK", ".......KHHHHHHHHHK",
        ".......KKKKKKKKKKK"]
BELOW = ["KKKKKKKKK", "KyyyyyyyK", ".KyyyyyK.", "..KyyyK..", "...KyK...", "....K...."]  # 손 곁의 작은 ▼


def cursor(rows, mark=False):
    im = Image.new("RGBA", (32, 32))
    paint(im, rows, 0, 0)
    if mark:
        paint(im, BELOW, 21, 18)
    return im


def sheet():
    """story_ui.png와 이름 → [x, y, w, h]"""
    pieces = {"dialog": dialog_frame(*DIALOG), "icon_officers": plaque(g_officers), "icon_items": plaque(g_items),
              "icon_map": plaque(g_map), "icon_func": plaque(g_func), "title": title()}
    marker = Image.new("RGBA", (len(MARKER[0]), len(MARKER)))
    paint(marker, MARKER, 0, 0)
    pieces.update(marker=marker, tail_down=tail(), tail_up=tail().transpose(Image.Transpose.FLIP_TOP_BOTTOM))
    pieces.update(cursor_arrow=cursor(ARROW), cursor_hand=cursor(HAND), cursor_next=cursor(HAND, True))
    out = Image.new("RGBA", (DIALOG[0], DIALOG[1] + 36)); layout = {}; x = 0
    out.alpha_composite(pieces["dialog"], (0, 0)); layout["dialog"] = [0, 0, *DIALOG]
    for name in ("icon_officers", "icon_items", "icon_map", "icon_func", "title", "marker", "tail_down", "tail_up",
                 "cursor_arrow", "cursor_hand", "cursor_next"):
        im = pieces[name]; out.alpha_composite(im, (x, DIALOG[1] + 2)); layout[name] = [x, DIALOG[1] + 2, im.width, im.height]; x += im.width + 2
    for i, (name, im) in enumerate(exit_arrows().items()):  # 시트 끝에 2×2로
        at = (x + i % 2 * 18, DIALOG[1] + 2 + i // 2 * 18)
        out.alpha_composite(im, at); layout[name] = [*at, *im.size]
    return out, layout


def chiyang_art():
    """서술 삽화 416×224: 고구려군이 치양 들판에 진을 친 모습. 해 질 녘 하늘, 먼 산, 목책 안의 막사와 붉은 깃발"""
    import random
    from terrain import dith
    W2, H2 = 416, 224
    im = Image.new("RGBA", (W2, H2)); q = im.load(); rnd = random.Random(369)
    far = lambda x: 96 - 22 * math.sin(x / 61 + 1) - 9 * math.sin(x / 23) - 4 * math.sin(x / 7.7)
    mid = lambda x: 124 - 12 * math.sin(x / 47 + 3) - 5 * math.sin(x / 17)
    for y in range(H2):
        for x in range(W2):
            if y < far(x):  # 하늘: 위는 짙고 땅 가까이는 노을빛
                t = y / 100
                c = "N" if t < .25 else ("n" if dith(x, y, (t - .25) * 4) else "N") if t < .5 else ("c" if dith(x, y, (t - .5) * 3) else "n") if t < .8 else ("h" if dith(x, y, (t - .8) * 3) else "c")
            elif y < mid(x):  # 먼 산: 푸른 그늘
                c = "n" if dith(x, y, .35 + (y - far(x)) / 60) else "N"
            elif y < 150:  # 가까운 언덕과 들
                c = "G" if y < mid(x) + 3 else "g" if dith(x, y, .5 + .3 * math.sin(x / 30)) else "G"
            else:
                c = "l" if dith(x, y, .35 + .25 * math.sin(x / 19 + y / 11)) else "g"
            q[x, y] = MIX[c] + (255,)
    d = ImageDraw.Draw(im)
    for cx, cy, r in ((70, 30, 14), (300, 22, 18), (210, 46, 10)):  # 구름
        for k in range(3):
            d.line((cx - r + k * 4, cy + k, cx + r - k * 3, cy + k), fill=MIX["h" if k == 0 else "c"] + (255,))
    # 목책: 들판을 가로지르는 통나무 울
    for x in range(40, 380, 3):
        top = 150 - (x // 3 * 7) % 3
        for y in range(top, 162): q[x, y] = MIX["b" if y > top + 1 else "s"] + (255,)
        q[x + 1, top + 2] = MIX["B"] + (255,)
    d.line((40, 154, 380, 154), fill=MIX["B"] + (255,))
    tents = sorted(((rnd.randint(60, 360), rnd.randint(128, 146)) for _ in range(16)), key=lambda t: t[1])
    for x, y in tents:  # 막사: 흰 천 맞배, 앞 자락은 그늘
        for k in range(10):
            d.line((x - k, y + k, x, y + k), fill=MIX["w" if k < 7 else "h"] + (255,))
            d.line((x, y + k, x + k + 2, y + k), fill=MIX["h" if (k + x) % 3 else "H"] + (255,))
        d.line((x, y, x, y + 9), fill=MIX["B"] + (255,)); d.point((x, y - 1), fill=MIX["B"] + (255,))
    for x in range(52, 372, 26):  # 붉은 깃발
        y = 104 + (x * 13) % 18
        d.line((x, y, x, 152), fill=MIX["B"] + (255,))
        for k in range(7):
            d.line((x + 1, y + k, x + 9 - k // 2, y + k + (k > 3)), fill=MIX["r" if k % 3 else "R"] + (255,))
    for x0, x1 in ((60, 150), (170, 260), (280, 370)):  # 목책 앞에 줄지어 선 군사 세 무리: 검은 머리, 붉은 몸, 창
        for row, y in enumerate((168, 176, 184, 192)):
            for x in range(x0 + row % 2 * 2, x1, 5):
                q[x, y] = MIX["K"] + (255,); q[x, y + 1] = MIX["r"] + (255,); q[x + 1, y + 1] = MIX["R"] + (255,)
                q[x, y + 2] = MIX["R"] + (255,); q[x + 1, y + 2] = MIX["K"] + (255,)
                d.line((x + 2, y - 5, x + 2, y + 2), fill=MIX["H"] + (255,)); q[x + 2, y - 6] = MIX["w"] + (255,)
    for x0 in (22, 394):  # 앞쪽 소나무 그림자: 겹친 세모 잎
        d.line((x0, 150, x0, 210), fill=MIX["K"] + (255,), width=3)
        for k, y in enumerate((118, 134, 150, 166)):
            w = 9 + k * 4
            for yy in range(14):
                d.line((x0 - w * yy // 14, y + yy, x0 + w * yy // 14, y + yy), fill=MIX["G" if (yy + k) % 4 else "K"] + (255,))
    for y in range(206, H2):  # 앞 풀숲
        for x in range(W2):
            if y > 214 - 4 * math.sin(x / 9) or dith(x, y, (y - 206) / 18): q[x, y] = MIX["G"] + (255,)
    return im
