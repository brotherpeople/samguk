extends "res://tests/t.gd"

var R
var s
var ai

func before_each():
	R = RulesData.load_default()
	ai = EnemyAI.new()
	use_map("gggggggggggg\ngggggggggggg\ngggggggggggg\ngggggggggggg")

func use_map(map: String) -> void:
	s = BattleState.load_battle(map, '{"units": []}', R, 1)

func mk(cls: String, cell: Vector2i, side := 0, troops := 500) -> Unit:
	var u := Unit.new()
	u.cls = cls; u.cell = cell; u.side = side
	u.nation = "baekje" if side == 0 else "goguryeo"
	u.might = 60; u.lead = 60; u.level = 5
	u.troops = troops; u.max_troops = 500; u.morale = 70
	u.facing = 1 if side == 0 else -1
	u.is_flag = cls == "flag"
	s.units.append(u)
	return u

func dist(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

func test_picks_highest_damage_then_lowest_troops():
	var att = mk("foot", Vector2i(4, 1))
	var a = mk("foot", Vector2i(2, 1), 1, 100); a.lead = 90
	var b = mk("foot", Vector2i(6, 1), 1, 400); b.lead = 40
	var p = ai.plan(s, att)
	eq(p.target, b, "more damage beats fewer troops")
	eq(dist(p.move_to, b.cell), 1)
	eq(att.cell, Vector2i(4, 1)); eq(att.facing, 1)
	eq(p.retreat_to, null)
	b.lead = 90
	eq(ai.plan(s, att).target, a, "same damage, fewer troops")
	b.troops = 100
	eq(ai.plan(s, att).target, a, "full tie, units order")

func test_archer_keeps_distance_two():
	var archer = mk("archer", Vector2i(0, 0))
	var foe = mk("foot", Vector2i(4, 0), 1)
	var p = ai.plan(s, archer)
	eq(p.target, foe); eq(dist(p.move_to, foe.cell), 2)
	ai.run_phase(s)
	ok(foe.troops < 500); eq(archer.troops, 500, "no counter"); ok(archer.acted)

func test_advances_toward_nearest_when_no_target():
	use_map("gggggggggggggggg\ngggggggggggggggg")
	var u = mk("foot", Vector2i(0, 0))
	mk("foot", Vector2i(15, 0), 1)
	var p = ai.plan(s, u)
	eq(p.target, null); eq(p.move_to, Vector2i(4, 0))
	eq(u.cell, Vector2i(0, 0)); eq(u.facing, 1)

func test_nearest_is_by_movement_cost():
	# The enemy on the left is closer in cells but behind a river with a ford far away.
	use_map("ggggwggggggggggg\nggggwggggggggggg\nggggwggggggggggg\nggggwggggggggggg\nggggwggggggggggg\nggggwggggggggggg\ngggggggggggggggg")
	var u = mk("foot", Vector2i(6, 0))
	mk("foot", Vector2i(2, 0), 1)
	mk("foot", Vector2i(15, 0), 1)
	eq(ai.plan(s, u).move_to, Vector2i(10, 0))

func test_hit_and_run_retreats_from_baekje_foot():
	use_map("gggggggggggg")
	var cav = mk("cavalry", Vector2i(6, 0), 1); cav.hit_and_run = true
	var foot = mk("foot", Vector2i(4, 0))
	mk("cavalry", Vector2i(11, 0)).lead = 100  # not a foot unit, and the poorer target
	foot.troops = 100
	var p = ai.plan(s, cav)
	eq(p.target, foot); eq(p.move_to, Vector2i(5, 0))
	eq(p.retreat_to, Vector2i(10, 0))
	eq(cav.cell, Vector2i(6, 0)); eq(cav.facing, -1)
	foot.troops = 500
	s.phase = 1
	ai.run_phase(s)
	eq(cav.cell, Vector2i(10, 0)); ok(cav.acted); ok(not s.hit_and_run_pending(cav))

func test_hit_and_run_without_foot_retreats_from_nearest_enemy():
	use_map("gggggggggggg")
	var cav = mk("cavalry", Vector2i(6, 0), 1); cav.hit_and_run = true
	mk("cavalry", Vector2i(4, 0))
	eq(ai.plan(s, cav).retreat_to, Vector2i(10, 0))

func test_flag_and_leader_hold_until_within_4():
	for cls in ["flag", "cavalry"]:
		before_each()
		var u = mk(cls, Vector2i(6, 1), 1); u.is_leader = cls == "cavalry"
		var foe = mk("foot", Vector2i(1, 1))
		var p = ai.plan(s, u)
		eq(p.move_to, u.cell, cls); eq(p.target, null, cls)
		foe.cell = Vector2i(2, 1)
		p = ai.plan(s, u)
		eq(p.target, foe, cls); eq(dist(p.move_to, foe.cell), 1, cls)

func test_scholar_joins_most_allies_and_buffs():
	var scholar = mk("scholar", Vector2i(0, 0))
	var a = mk("foot", Vector2i(2, 0)); var b = mk("foot", Vector2i(2, 2))
	a.acted = true; b.acted = true
	mk("foot", Vector2i(11, 3), 1)
	var p = ai.plan(s, scholar)
	eq(p.move_to, Vector2i(2, 1)); eq(p.target, null)
	ai.run_phase(s)
	eq(scholar.cell, Vector2i(2, 1)); ok(scholar.acted)
	eq(a.buff_turn, 2); eq(b.buff_turn, 2)

func test_scholar_uses_its_buff_range():
	R.equipment["jukgan"] = {"buff_range": 1}
	var scholar = mk("scholar", Vector2i(0, 0)); scholar.equip = "jukgan"
	var far = mk("foot", Vector2i(2, 0)); far.acted = true
	mk("foot", Vector2i(11, 3), 1)
	var p = ai.plan(s, scholar)
	eq(p.move_to, Vector2i(0, 0), "already in reach: stays")
	ai.run_phase(s)
	eq(far.buff_turn, 2)

func test_lone_scholar_stays():
	var scholar = mk("scholar", Vector2i(3, 1))
	mk("foot", Vector2i(11, 3), 1)
	ai.run_phase(s)
	eq(scholar.cell, Vector2i(3, 1)); ok(scholar.acted)
	eq(s.log, [])

func test_run_phase_only_ready_units_of_the_phase_side():
	var done = mk("foot", Vector2i(0, 0)); done.acted = true
	var hid = mk("foot", Vector2i(0, 1)); hid.hidden = true
	var ready = mk("foot", Vector2i(0, 2))
	var foe = mk("foot", Vector2i(11, 0), 1)
	ai.run_phase(s)
	eq(done.cell, Vector2i(0, 0)); eq(hid.cell, Vector2i(0, 1)); ok(not hid.acted)
	ok(ready.acted); ok(ready.cell != Vector2i(0, 2))
	eq(foe.cell, Vector2i(11, 0)); ok(not foe.acted)
	eq(s.phase, 0); eq(s.turn, 1)

func test_full_battle_autoplay():
	var map_text := FileAccess.get_file_as_string("res://data/maps/chiyang.txt")
	var json := FileAccess.get_file_as_string("res://data/maps/chiyang.json")
	var wins := 0
	var losses := 0
	var turns: Array[int] = []
	for seed_value in range(1, 21):
		s = BattleState.load_battle(map_text, json, R, seed_value)
		# A phase that never ends the battle would loop forever, so cap the phases.
		for i in Conditions.turn_limit(s.lose) * 2:
			if s.result != 0:
				break
			ai.run_phase(s)
			s.end_phase()
		ok(s.result != 0, "seed %d has no result" % seed_value)
		ok(s.turn <= Conditions.turn_limit(s.lose), "seed %d turn %d" % [seed_value, s.turn])
		wins += int(s.result == 1)
		losses += int(s.result == -1)
		turns.append(s.turn)
	print("autoplay chiyang seeds 1-20: Baekje %d wins, %d losses, turns %d-%d" % [wins, losses, turns.min(), turns.max()])
