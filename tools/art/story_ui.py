# 대화창 테두리. 무늬는 백제의 연꽃무늬 수막새(네 귀)와 산수무늬 벽돌(위아래 띠)에서 새로 땄다.
# 옆 띠는 수막새 둘레의 구슬무늬. 바탕은 짙은 남색 N 한 색이라 글자가 잘 보인다.
import math

from PIL import Image, ImageDraw

from kit import paint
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
