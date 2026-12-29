# 쿼터뷰 장면의 사람 조형 24×32. 사선 4방향(dr, dl, ur, ul) × 걷기 2프레임.
# 왼쪽 방향은 완성 그림을 뒤집지 않고, 그릴 때 x 좌표만 뒤집는다(kit.mx와 같은 규칙). 빛은 늘 왼쪽 위라
# 그늘, 망토 자락, 얼굴의 밝은 면이 방향마다 새로 정해진다.
from PIL import Image

from kit import rim, shade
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
        """kit.shade에 x를 뒤집은 점을 넘긴다. 빛은 그림 기준으로 늘 왼쪽 위다"""
        shade(s.im, [(sh[0], [(s.X(x), y + M) for x, y in sh[1]], *sh[2:]) for sh in shapes], cols, edge, reach=7)

    def done(s):
        b = s.im.getbbox(); assert b[0] >= M + 1 and b[1] >= M and b[2] <= M + W - 1 and b[3] <= M + H - 1, [v - M for v in b]
        im = rim(s.im.crop((M, M, M + W, M + H)))
        for y in range(29, 32):  # 발밑 그림자: 빈 칸에만, 바둑판으로 성글게 찍어 검은 신과 갈라 보이게 한다
            for x in range(6 + (y == 31) * 2, 18 - (y == 31) * 2):
                if im.getpixel((x, y))[3] == 0 and (x + y) % 2 == 0: im.putpixel((x, y), MIX["K"] + (255,))
        return im


# 근초고왕: 자주색 큰 소매 옷(R의 밝은 면에 n을 섞어 자주로 보이게), 금꽃 장식의 검은 관, 흰 가죽띠, 파란 바지, 검은 신, 파란 망토
ROBE = ["Rn", "RnRR", "R", "R", "RRRN"]
CAPE = "cnN"
TROUSER = "nNN"

# 머리(오른쪽 아래를 보는 4분의 3 얼굴, 10×10): 얼굴이 오른쪽으로 쏠리고 왼쪽에 귀와 뒷머리, 코끝이 오른쪽으로 나온다
HEAD_DR = """
...KKKK...
..KhHKKK..
.KhHKKKKK.
.KKKKKKKK.
.KKsssss..
.KbsKssKs.
.Kbsssssss
..bssBKKs.
...bsKKs..
....bKK...
""".split()
# 머리(오른쪽 위를 보는 4분의 3 뒷모습): 관과 상투 머리, 오른쪽 끝에 귀와 볼 한 줄
HEAD_UR = """
...KKKK...
..KhHKKK..
.KhHKKKKK.
.KHKKKKKK.
.KKKKKKKKb
.KKHKKKKbs
.KHKKKKKbs
..KKKKKKb.
...KKKKb..
....bbb...
""".split()
FLOWER = ["y.y", "yyy", ".b."]  # 관 앞에 꽂은 금꽃 하나(양옆에 두면 뿔처럼 읽힌다)
SHOE = ["Hhh.", "KKKH"]  # 검은 가죽신: 윗면에 밝은 테를 둬 그림자와 갈린다
HEEL = [".hH", "KKK"]


def king(facing, f):
    """몸을 사선으로 튼다: 가까운 어깨와 소매(왼쪽)는 넓게, 먼 쪽(오른쪽)은 좁게 몸 뒤로 숨는다.
    머리는 작게, 몸통은 가늘게, 다리는 포 밑으로 길게 보인다. 두 프레임은 두 다리가 번갈아 나간 보폭이다"""
    back = facing[0] == "u"
    d = Doll(facing[1] == "l")
    sw = 1 if f else -1  # 소매와 망토 자락이 걸음에 따라 흔들린다
    # 다리: (엉덩이, 발목)을 프레임마다 정한다. 앞모습은 오른쪽 아래로, 뒷모습은 오른쪽 위로 내딛는다
    if back:
        near, far = [(((10, 21), (8, 28)), ((12, 20), (14, 26))), (((10, 20), (10, 26)), ((12, 21), (13, 28)))][f]
    else:
        near, far = [(((12, 21), (14, 28)), ((10, 21), (8, 27))), (((10, 21), (7, 28)), ((12, 21), (13, 27)))][f]
    torso = [(9, 12), (14, 12), (15, 15), (15, 22), (13, 23), (9, 23), (8, 21), (8, 15)]
    if not back:  # 등 뒤 망토: 등이 왼쪽 위를 보므로 왼쪽으로 자락이 보인다
        d.part([("p", [(8, 11), (12, 11), (9, 14), (7, 19), (4 - sw, 23), (7, 24), (9, 23)])], CAPE)
    for (hip, ank), cols in ((far, "NNK"), (near, TROUSER)):
        d.part([("l", [hip, ank], 3)], cols)
        d.text(HEEL if back else SHOE, ank[0] - 1, ank[1])  # 앞모습은 발등, 뒷모습은 뒤꿈치
    if back:
        fs = [(14, 12), (16, 14), (17, 19), (17 + sw, 21), (15 + sw, 21), (14, 16)]  # 먼 소매: 좁다
        ns = [(9, 12), (7, 13), (4, 18), (4 - sw, 22), (8 - sw, 22), (9, 16)]
        d.part([("p", fs)], ROBE)
        d.part([("p", torso)], ROBE)
        d.part([("p", ns)], ROBE)
        for q in (fs, ns): d.part([("l", [q[3], q[4]], 1)], "yyy", None)
        # 망토가 등을 덮는다. 가까운 쪽 소매는 옆으로 드러난다
        d.part([("p", [(8, 11), (14, 11), (16, 14), (16 + sw, 22), (11, 23), (7 - sw, 22), (7, 14)])], CAPE)
        for a, b in (((10, 14), (9, 21)), ((12, 14), (12, 22)), ((15, 14), (15, 21))): d.part([("l", [a, b], 1)], "NNN", None)
        d.part([("l", [(8, 12), (14, 12)], 1)], "yyy", None)
        d.text(HEAD_UR, 6, 2)
        d.text(FLOWER, 9, 0)
    else:
        fs = [(14, 12), (16, 14), (17, 19), (17 + sw, 21), (15 + sw, 21), (15, 16)]  # 먼 소매: 몸 뒤로 반쯤 숨는다
        ns = [(9, 12), (7, 13), (4, 18), (4 - sw, 22), (9 - sw, 22), (10, 16)]
        d.part([("p", fs)], ROBE); d.part([("l", [fs[3], fs[4]], 1)], "yyy", None)
        d.text(["s"], 16 + sw, 22)
        # 몸판: 앞섶이 오른쪽(가는 쪽)으로 쏠리고, 띠로 허리를 가늘게 졸라맨다
        d.part([("p", torso)], ROBE)
        d.part([("l", [(12, 12), (14, 15), (14, 22)], 1)], "NNN", None)  # 여민 깃 선
        d.part([("l", [(11, 12), (13, 14)], 1)], "www", None)
        d.part([("l", [(8, 17), (15, 17)], 1)], "www", None); d.put(13, 17, "y")
        d.part([("p", [(8, 11), (11, 11), (9, 14), (7, 14)])], CAPE)  # 가까운 어깨에 걸친 망토
        d.part([("p", ns)], ROBE); d.part([("l", [ns[3], ns[4]], 1)], "yyy", None)
        d.text(["ss", "bs"], 5 - sw, 22)
        d.text(HEAD_DR, 7, 2)
        d.text(FLOWER, 11, 0)
    return d.done()


WHO = {"geunchogo": king}


def person(who, facing, frame):
    assert facing in ("dr", "dl", "ur", "ul") and frame in (0, 1)
    return WHO[who](facing, frame)
