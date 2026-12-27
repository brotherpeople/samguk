# 16색 고정 팔레트(MIX)와 행동을 마친 부대의 어둡게 대응표(DIM)
def hx(s): return [tuple(int(c, 16) * 17 for c in t) for t in s.split()]

NAMES = "K B b s w G g l N n c r R y H h".split()
MIX = dict(zip(NAMES, hx("110 421 A63 DA7 FEC 232 562 994 124 358 8BC C31 611 EB3 443 BA9")))

# 대응표에 없는 색(K, N, G)은 그대로 둔다
DIM = {n: n for n in NAMES} | dict(zip("w h H y b s r R c n g l B".split(), "h H B b B b R K n N G H K".split()))

# 범위 밖 맵에 쓰는 한 단계 어두운 팔레트 (화면 페이드의 Fx.LEVELS[1]과 같다)
def scaled(c, level=0.7): return tuple(round(v * level) for v in c)
