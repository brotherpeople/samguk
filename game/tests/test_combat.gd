extends "res://tests/t.gd"
var R; var M; var C
func before_each():
	R = RulesData.load_default(); R.misc.damage_mult = 1.0  # the formula before the multiplier
	M = BattleMap.from_text("gggg\ngffg\ngggg", R); C = Combat.new(R, M)
func u(cls, cell, nat, might, lead, lv := 5, side := 0):
	var x = Unit.new(); x.cls = cls; x.cell = cell; x.nation = nat; x.might = might; x.lead = lead; x.level = lv
	x.side = side; x.troops = 500; x.morale = 70; x.buff_turn = -1; return x
func test_base_formula():
	# 공격력 70+10+10=90, 방어력 60+10+10=80, 기본 100, 사기 0.88, 숲 0.85 → 74.8 → 75
	var a = u("foot", Vector2i(0, 1), "baekje", 70, 50); var d = u("cavalry", Vector2i(1, 1), "goguryeo", 50, 60, 5, 1)
	eq(C.expected(a, d, [a, d], 1), 75)
func test_cavalry_plain_bonus():
	# 공격력 50+10+14=74, 방어력 50+10+14=74, 기본 74, ×0.88 ×1.1 = 71.6 → 72
	var a = u("cavalry", Vector2i(0, 0), "goguryeo", 50, 50, 5, 1); var d = u("foot", Vector2i(1, 0), "silla", 50, 50)
	eq(C.expected(a, d, [a, d], 1), 72)
func test_phalanx_two_neighbors():
	var a = u("cavalry", Vector2i(1, 0), "goguryeo", 50, 50, 5, 1); var d = u("foot", Vector2i(2, 0), "baekje", 50, 50)
	var n1 = u("foot", Vector2i(3, 0), "baekje", 1, 1); var n2 = u("foot", Vector2i(2, 1), "baekje", 1, 1)
	eq(C.expected(a, d, [a, d, n1, n2], 1), 57)  # 74 × 0.88 × 1.1 × 0.8 = 57.3 → 57
func test_damage_mult():
	var a = u("foot", Vector2i(0, 1), "baekje", 70, 50); var d = u("cavalry", Vector2i(1, 1), "goguryeo", 50, 60, 5, 1)
	R.misc.damage_mult = 1.8
	eq(C.expected(a, d, [a, d], 1), 135)  # 74.8 × 1.8 = 134.6
func test_min_damage_and_roll_range():
	var a = u("scholar", Vector2i(0, 0), "baekje", 1, 1, 1); var d = u("foot", Vector2i(1, 0), "silla", 99, 99, 30, 1)
	eq(C.expected(a, d, [a, d], 1), 10)
	var rng = RandomNumberGenerator.new(); rng.seed = 1
	for i in 200:
		var r = C.roll(100, rng); ok(r >= 90 and r <= 110, str(r))
func test_ranges_and_counter():
	var ar = u("archer", Vector2i(0, 0), "baekje", 50, 50)
	ok(not C.can_attack(ar, Vector2i(1, 0), ar.cell)); ok(C.can_attack(ar, Vector2i(2, 0), ar.cell))
	var sil = u("archer", Vector2i(0, 0), "silla", 50, 50); ok(C.can_attack(sil, Vector2i(3, 0), sil.cell))
	var f = u("foot", Vector2i(1, 0), "baekje", 50, 50); var cav = u("cavalry", Vector2i(2, 0), "goguryeo", 50, 50, 5, 1)
	var t = u("tiger", Vector2i(1, 0), "silla", 50, 50)
	near(C.counter_ratio(t, cav), 0.5); near(C.counter_ratio(t, u("archer", Vector2i(3, 0), "baekje", 50, 50)), 0.0)
	t.morale = 20; near(C.counter_ratio(t, cav), 0.0)
	near(C.counter_ratio(f, cav), 0.0)
func test_scholar_buff():
	var a = u("foot", Vector2i(0, 1), "baekje", 70, 50); var d = u("cavalry", Vector2i(1, 1), "goguryeo", 50, 60, 5, 1)
	a.buff_turn = 1
	eq(C.expected(a, d, [a, d], 1), 102)  # (90×1.2×2 − 80) × 0.88 × 0.85 = 101.7 → 102
	eq(C.expected(a, d, [a, d], 2), 75)  # 지난 강화
	a.buff_turn = -1; d.buff_turn = 1
	eq(C.expected(a, d, [a, d], 1), 63)  # (90×2 − 80×1.2) × 0.88 × 0.85 = 62.8 → 63
	eq(C.expected(a, d, [a, d], 2), 75)
func test_preview():
	var cav = u("cavalry", Vector2i(0, 0), "goguryeo", 50, 50, 5, 1); var t = u("tiger", Vector2i(1, 0), "silla", 50, 50)
	# 피해: (74×2 − 66) × 0.88 × 1.1 = 79.4 → 79
	# 반격: (78×2 − 70) × 0.88 × 0.9 = 68.1 → 68, ×0.5 = 34
	eq(C.preview(cav, t, [cav, t], 1), {"damage": 79, "counter": 34})
	var ar = u("archer", Vector2i(0, 0), "baekje", 50, 50); var far = u("foot", Vector2i(2, 0), "silla", 50, 50, 5, 1)
	eq(C.preview(ar, far, [ar, far], 1), {"damage": 62, "counter": 0})  # (72×2 − 74) × 0.88 = 61.6 → 62
func test_only_tiger_counters():
	var att = u("foot", Vector2i(0, 0), "goguryeo", 50, 50, 5, 1)
	for cls in ["foot", "cavalry", "flag"]:
		near(C.counter_ratio(u(cls, Vector2i(1, 0), "silla", 50, 50), att), 0.0, 0.001, cls)
	near(C.counter_ratio(u("tiger", Vector2i(1, 0), "silla", 50, 50), att), 0.5)
func test_baekje_foot_no_counter():
	var att = u("foot", Vector2i(0, 0), "goguryeo", 50, 50, 5, 1)
	near(C.counter_ratio(u("foot", Vector2i(1, 0), "baekje", 50, 50), att), 0.0)
