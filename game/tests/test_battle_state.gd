extends "res://tests/t.gd"

const MAP := "gggggggg\nggwggggg\ngggggggg\nggggvggg"

var R
var s

func before_each():
	R = RulesData.load_default()
	s = BattleState.load_battle(MAP, '{"units": []}', R, 1)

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

# The given units stand in for the king and the boss under Chiyang's conditions.
func use_chiyang(king: Unit, boss: Unit) -> void:
	if king != null:
		king.id = "geunchogo"
	if boss != null:
		boss.id = "goguryeo_leader"
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/chiyang.json"))
	s.win = data.win
	s.lose = data.lose

func test_move_sets_facing_and_cancel_restores():
	var u = mk("foot", Vector2i(3, 0)); u.facing = -1
	var foe = mk("foot", Vector2i(6, 0), 1)
	s.move(u, Vector2i(5, 0))
	eq(u.cell, Vector2i(5, 0)); eq(u.facing, 1)
	eq(s.log[-1].path, [Vector2i(4, 0), Vector2i(5, 0)] as Array[Vector2i], "path from before the move")
	eq(s.unit_at(Vector2i(5, 0)), u); eq(s.unit_at(Vector2i(3, 0)), null)
	s.move(u, Vector2i(4, 0))
	eq(u.cell, Vector2i(5, 0), "no second move before attacking")
	ok(s.cancel_move(u))
	eq(u.cell, Vector2i(3, 0)); eq(u.facing, -1)
	ok(not s.cancel_move(u), "nothing left to cancel")
	s.move(u, Vector2i(5, 0))
	s.move(mk("foot", Vector2i(1, 2)), Vector2i(1, 3))
	s.attack(u, foe)
	ok(not s.cancel_move(u), "after attack")
	eq(u.cell, Vector2i(5, 0)); ok(u.acted)

func test_cancel_refused_when_origin_taken():
	var a = mk("foot", Vector2i(0, 0)); var b = mk("foot", Vector2i(0, 1))
	s.move(a, Vector2i(1, 0)); s.move(b, Vector2i(0, 0))
	ok(not s.cancel_move(a)); eq(a.cell, Vector2i(1, 0))

func test_vertical_move_keeps_facing():
	var u = mk("foot", Vector2i(0, 0)); u.facing = -1
	s.move(u, Vector2i(0, 2))
	eq(u.facing, -1)

func test_attack_morale_changes():
	var att = mk("foot", Vector2i(3, 0)); var def = mk("tiger", Vector2i(4, 0), 1)
	def.facing = 1
	var expected_damage = s.combat.expected(att, def, s.units, 1)
	var res = s.attack(att, def)
	eq(def.morale, 65); eq(att.morale, 65, "counter is a hit")
	eq(att.facing, 1); eq(def.facing, -1)
	eq(def.troops, 500 - res.damage); eq(att.troops, 500 - res.counter)
	ok(res.damage >= floori(expected_damage * 0.9) and res.damage <= ceili(expected_damage * 1.1), str(res.damage))
	ok(res.counter > 0); eq(res.killed, []); eq(res.flag_fell, -1)
	eq(s.log.map(func(e): return e.type), ["attack", "counter"])

func test_kill_morale_changes():
	var att = mk("foot", Vector2i(3, 0)); var def = mk("foot", Vector2i(4, 0), 1, 1)
	var near_ally = mk("foot", Vector2i(4, 1), 1); var far_ally = mk("foot", Vector2i(7, 3), 1)
	var res = s.attack(att, def)
	eq(res.killed, [def]); eq(res.counter, 0); eq(def.troops, 0)
	eq(att.morale, 80); eq(near_ally.morale, 60); eq(far_ally.morale, 70)
	eq(s.unit_at(Vector2i(4, 0)), null)
	eq(s.log.map(func(e): return e.type), ["attack", "down"])

func test_counter_kill_morale_and_clamp():
	var att = mk("foot", Vector2i(3, 0), 0, 1); var def = mk("tiger", Vector2i(4, 0), 1)
	var ally = mk("foot", Vector2i(3, 1)); ally.morale = 5
	def.morale = 100
	var res = s.attack(att, def)
	eq(res.killed, [att]); eq(def.morale, 100, "-5 then +10, capped"); eq(ally.morale, 0)

func test_counter_matches_preview_range():
	var att = mk("foot", Vector2i(3, 0)); var def = mk("tiger", Vector2i(4, 0), 1); def.morale = 22
	var shown = s.combat.preview(att, def, s.units, 1).counter
	var res = s.attack(att, def)
	ok(absi(res.counter - shown) <= ceili(shown * 0.1) + 1, "%d vs %d" % [res.counter, shown])

func test_counter_kills_attacker_triggers_defeat():
	var king = mk("cavalry", Vector2i(3, 0), 0, 1); king.is_leader = true
	var def = mk("tiger", Vector2i(4, 0), 1)
	use_chiyang(king, null)
	s.attack(king, def)
	eq(s.result, -1)

func test_flag_collapse_halves_once_min_one():
	var att = mk("foot", Vector2i(3, 0))
	var flag1 = mk("flag", Vector2i(4, 0), 1, 1)
	var strong = mk("foot", Vector2i(7, 0), 1, 300); var weak = mk("foot", Vector2i(7, 1), 1, 1)
	var hid = mk("cavalry", Vector2i(7, 2), 1, 301); hid.hidden = true
	weak.morale = 0
	var flag2 = mk("flag", Vector2i(4, 1), 1, 1); flag2.cell = Vector2i(5, 3)
	var res = s.attack(att, flag1)
	eq(res.flag_fell, 1); eq(s.flag_fallen, [false, true])
	eq(strong.troops, 150); eq(strong.morale, 35); eq(weak.troops, 1); eq(weak.morale, 1)
	eq(hid.troops, 150, "hidden included"); eq(att.troops, 500, "other side untouched")
	var att2 = mk("foot", Vector2i(4, 3))
	res = s.attack(att2, flag2)
	eq(res.flag_fell, -1); eq(strong.troops, 150)

func test_flag_collapse_on_counter():
	var flag = mk("flag", Vector2i(3, 0), 0, 1); var def = mk("tiger", Vector2i(4, 0), 1)
	var friend = mk("foot", Vector2i(0, 0), 0, 300)
	var res = s.attack(flag, def)
	eq(res.killed, [flag]); eq(res.flag_fell, 0)
	eq(friend.troops, 150); eq(friend.morale, 35)

func test_waver_reduces_move_and_counter():
	var u = mk("foot", Vector2i(0, 0)); u.morale = 20
	var reach = s.move_range(u)
	eq(reach[Vector2i(0, 0)], 3); ok(reach.has(Vector2i(3, 0))); ok(not reach.has(Vector2i(4, 0)))
	var att = mk("foot", Vector2i(1, 0), 1)
	eq(s.attack(att, u).counter, 0)
	var tiger = mk("tiger", Vector2i(5, 1)); tiger.morale = 20
	eq(s.attack(mk("foot", Vector2i(4, 1), 1), tiger).counter, 0, "wavering tiger")

func test_hit_and_run():
	var cav = mk("cavalry", Vector2i(7, 0), 1); cav.hit_and_run = true
	var def = mk("foot", Vector2i(4, 0))
	s.move(cav, Vector2i(5, 0))
	s.attack(cav, def)
	ok(s.hit_and_run_pending(cav)); ok(not cav.acted)
	ok(not s.cancel_move(cav))
	eq(s.move_range(cav)[cav.cell], 4)
	s.move(cav, Vector2i(7, 2))
	eq(cav.cell, Vector2i(7, 2)); ok(cav.acted); ok(not s.hit_and_run_pending(cav))
	s.move(cav, Vector2i(7, 3))
	eq(cav.cell, Vector2i(7, 2), "no third move")

func test_hit_and_run_finish_and_death():
	var cav = mk("cavalry", Vector2i(5, 0), 1); cav.hit_and_run = true
	var def = mk("tiger", Vector2i(4, 0))
	s.attack(cav, def)
	s.finish(cav)
	ok(cav.acted); ok(not s.hit_and_run_pending(cav))
	var dying = mk("cavalry", Vector2i(3, 0), 1, 1); dying.hit_and_run = true
	s.attack(dying, def)
	ok(not s.hit_and_run_pending(dying))

func test_counter_waver_keeps_hit_and_run_budget():
	var cav = mk("cavalry", Vector2i(7, 0), 1); cav.hit_and_run = true; cav.morale = 25
	var def = mk("tiger", Vector2i(4, 0))
	s.move(cav, Vector2i(5, 0))
	s.attack(cav, def)
	eq(cav.morale, 20)
	eq(s.move_range(cav)[cav.cell], 4, "budget fixed before the counter")

func test_pending_runner_is_finished_and_cannot_attack_again():
	var a = mk("cavalry", Vector2i(5, 0), 1); a.hit_and_run = true
	var b = mk("cavalry", Vector2i(3, 0), 1); b.hit_and_run = true
	var def = mk("foot", Vector2i(4, 0))
	s.attack(a, def)
	var troops = def.troops
	var events = s.log.size()
	eq(s.attack(a, def), {"damage": 0, "counter": 0, "killed": [], "flag_fell": -1})
	eq(def.troops, troops); eq(s.log.size(), events); ok(s.hit_and_run_pending(a))
	s.attack(b, def)
	ok(a.acted); ok(not s.hit_and_run_pending(a)); ok(s.hit_and_run_pending(b))
	troops = def.troops
	eq(s.attack(a, def).damage, 0); eq(def.troops, troops); ok(s.hit_and_run_pending(b))

func test_tiger_and_flag_have_no_hit_and_run():
	var def = mk("foot", Vector2i(4, 0))
	for cls in ["tiger", "flag"]:
		var u = mk(cls, Vector2i(5, 0), 1)
		s.attack(u, def)
		ok(u.acted, cls); ok(not s.hit_and_run_pending(u), cls)
		u.troops = 0

func test_scholar_buff_lasts_until_next_player_phase():
	R.misc.damage_mult = 1.0
	var scholar = mk("scholar", Vector2i(3, 1)); var a = mk("foot", Vector2i(4, 1))
	var diagonal = mk("foot", Vector2i(4, 2)); var foe = mk("foot", Vector2i(3, 0), 1)
	var target = mk("foot", Vector2i(5, 1), 1)
	var plain = s.combat.expected(a, target, s.units, 1)
	s.scholar_buff(scholar)
	ok(scholar.acted); eq(a.buff_turn, 2); eq(diagonal.buff_turn, -1); eq(foe.buff_turn, -1)
	var buffed = s.combat.expected(a, target, s.units, s.turn)
	# (80×1.2×2 − 84) × 0.88 = 95.04, (80×2 − 84) × 0.88 = 66.88
	# the morale the buff adds (70 → 85) lifts the factor from 0.88 to 0.94: 101.5, and 71.4 without it
	eq(plain, 67); eq(buffed, 102)
	s.end_phase(); s.end_phase()
	eq(s.turn, 2); eq(s.phase, 0)
	eq(s.combat.expected(a, target, s.units, s.turn), 102)
	s.end_phase(); s.end_phase()
	eq(s.combat.expected(a, target, s.units, s.turn), 71)

func test_scholar_buff_raises_morale_up_to_the_max():
	var scholar = mk("scholar", Vector2i(3, 1)); var a = mk("foot", Vector2i(4, 1))
	var high = mk("foot", Vector2i(2, 1)); var diagonal = mk("foot", Vector2i(4, 2))
	high.morale = 95
	s.scholar_buff(scholar)
	eq(a.morale, 85); eq(high.morale, 100, "capped"); eq(diagonal.morale, 70); eq(scholar.morale, 70)
	eq(a.buff_turn, 2, "the attack buff is as before")
	eq(s.log[-1].targets, [high, a])
	eq(s.log[-1].morale, [100, 85])

func test_scholar_buff_without_a_target_gives_no_exp():
	var scholar = mk("scholar", Vector2i(3, 1)); mk("foot", Vector2i(4, 2))  # diagonal only
	scholar.officer = "goheung"
	s.scholar_buff(scholar)
	ok(scholar.acted); eq(scholar.exp, 0)

func test_village_heal_on_phase_start():
	var u = mk("foot", Vector2i(4, 3), 0, 400)
	var foe = mk("foot", Vector2i(0, 0), 1, 400)
	u.acted = true
	s.end_phase()
	eq(u.troops, 400, "not the enemy's phase"); eq(foe.troops, 400, "not on a village")
	s.end_phase()
	eq(u.troops, 450); ok(not u.acted)
	u.troops = 480
	s.end_phase(); s.end_phase()
	eq(u.troops, 500)

func test_phalanx_supporters_logged():
	var foe = mk("cavalry", Vector2i(2, 0), 1)
	var def = mk("foot", Vector2i(3, 0))
	var right = mk("foot", Vector2i(4, 0)); var below = mk("foot", Vector2i(3, 1))
	mk("archer", Vector2i(3, 2))
	s.attack(foe, def)
	eq(s.log[0].supporters, [right, below] as Array[Unit])
	near(s.log[0].phalanx, 0.2)
	right.troops = 0; below.troops = 0; foe.acted = false
	s.log.clear()
	s.attack(foe, def)
	eq(s.log[0].supporters, [] as Array[Unit])

func test_run_marked_on_move():
	var cav = mk("cavalry", Vector2i(7, 0), 1); cav.hit_and_run = true
	var def = mk("foot", Vector2i(4, 0))
	s.move(cav, Vector2i(5, 0))
	eq(s.log[-1].run, false)
	s.attack(cav, def)
	s.move(cav, Vector2i(7, 2))
	eq(s.log[-1].run, true)
	cav.acted = false
	s.attack(cav, def)
	s.move(cav, cav.cell)
	eq(s.log[-1].run, false, "staying put is not running away")
	ok(cav.acted)

func test_village_heals_morale():
	var u = mk("foot", Vector2i(4, 3))
	var plain = mk("foot", Vector2i(0, 0))
	mk("foot", Vector2i(7, 0), 1)
	s.end_phase(); s.end_phase()
	eq(u.morale, 80); eq(plain.morale, 70)
	eq(s.log, [{"type": "heal", "unit": u, "amount": 0, "troops": 500, "morale": 10}])
	u.morale = 95
	s.log.clear()
	s.end_phase(); s.end_phase()
	eq([u.morale, s.log[0].morale], [100, 5])
	s.log.clear()
	s.end_phase(); s.end_phase()
	eq(s.log, [], "nothing left to heal")

func test_ambush_appears_turn5_nearest_free():
	mk("foot", Vector2i(7, 3), 1)
	var blocker = mk("foot", Vector2i(2, 2))
	var hid = mk("cavalry", Vector2i(2, 2), 1); hid.hidden = true; hid.appear_turn = 5
	eq(s.unit_at(Vector2i(2, 2)), blocker)
	s.turn = 4
	s.end_phase()
	ok(hid.hidden, "turn 4")
	s.end_phase(); s.end_phase()
	eq(s.turn, 5); eq(s.phase, 1); ok(not hid.hidden)
	eq(hid.cell, Vector2i(1, 2), "(2,1) is river, then left before right and below")
	eq(s.unit_at(hid.cell), hid)

func test_ambush_appears_on_own_cell_when_free():
	mk("foot", Vector2i(7, 3), 1); mk("foot", Vector2i(0, 0))
	var hid = mk("cavalry", Vector2i(2, 2), 1); hid.hidden = true; hid.appear_turn = 5
	s.turn = 5
	s.end_phase()
	ok(not hid.hidden); eq(hid.cell, Vector2i(2, 2))

func test_victory_and_turn_limit():
	var att = mk("foot", Vector2i(3, 0)); var boss = mk("cavalry", Vector2i(4, 0), 1, 1)
	boss.is_leader = true
	mk("foot", Vector2i(7, 3), 1)
	use_chiyang(null, boss)
	s.attack(att, boss)
	eq(s.result, 1)
	before_each()
	mk("foot", Vector2i(0, 0)); mk("foot", Vector2i(7, 3), 1)
	use_chiyang(null, null)
	s.turn = 19
	s.end_phase(); s.end_phase()
	eq(s.result, 0); eq(s.turn, 20)
	s.end_phase()
	eq(s.result, 0)
	s.end_phase()
	eq(s.result, -1)

func test_victory_when_visible_enemies_gone():
	var att = mk("foot", Vector2i(3, 0)); var def = mk("foot", Vector2i(4, 0), 1, 1)
	var hid = mk("cavalry", Vector2i(7, 3), 1); hid.hidden = true
	s.attack(att, def)
	eq(s.result, 1)

func test_reach_checked_on_move():
	var a = mk("foot", Vector2i(3, 0)); mk("foot", Vector2i(7, 3), 1)
	a.id = "a"
	s.win = {"type": "reach", "units": [a.id], "cells": [[5, 0]]}
	s.move(a, Vector2i(5, 0))
	eq(s.result, 1)

func test_load_chiyang():
	var map_text := FileAccess.get_file_as_string("res://data/maps/chiyang.txt")
	var json := FileAccess.get_file_as_string("res://data/maps/chiyang.json")
	s = BattleState.load_battle(map_text, json, R, 7)
	eq(s.turn, 1); eq(s.phase, 0); eq(s.result, 0)
	var count := [0, 0]
	var flags := [0, 0]
	var hidden := []
	var runners := []
	var cells := {}
	var king: Unit
	for u: Unit in s.units:
		count[u.side] += 1
		if u.is_flag:
			flags[u.side] += 1
		if u.hidden:
			hidden.append(u)
		if u.hit_and_run:
			eq(u.side, 1, u.id)
			runners.append(u)
		ok(s.map.move_cost(u.cls, u.cell) > 0, u.id + " stands on a passable cell")
		ok(not cells.has(u.cell), u.id + " shares a cell")
		cells[u.cell] = true
		eq(u.facing, 1 if u.side == 0 else -1, u.id)
		eq(u.morale, 70); eq(u.troops, u.max_troops); ok(u.troops > 0)
		if u.is_leader and u.side == 0:
			king = u
		ok(u.id != "" and u.name != "" and u.might > 0 and u.lead > 0 and u.level > 0, u.id)
		eq(u.is_leader, u.id in ["geunchogo", "goguryeo_leader"], u.id)
	eq(count, [8, 11]); eq(flags, [0, 1])
	eq(hidden.size(), 2)
	for u: Unit in hidden:
		eq(u.side, 1); eq(u.cls, "cavalry"); eq(u.appear_turn, R.flag.ambush_turn)
		ok(absi(u.cell.x - king.cell.x) + absi(u.cell.y - king.cell.y) <= 4, "near the king")
	# leader, 3 cavalry, 2 ambush cavalry, 2 horse archers
	eq(runners.size(), 8)
	for u: Unit in runners:
		ok(u.cls in ["cavalry", "horse_archer"], u.id)
	eq(s.units.filter(func(u): return u.side == 1 and u.cls == "horse_archer").size(), 2)

func test_phalanx_logged():
	var att = mk("foot", Vector2i(3, 0), 1); var def = mk("foot", Vector2i(4, 0))
	s.attack(att, def)
	near(s.log[-1].phalanx, 0.0)
	mk("foot", Vector2i(5, 0))
	s.attack(mk("foot", Vector2i(4, 1), 1), def)
	ok(s.log[-1].phalanx >= 0.1, str(s.log[-1].phalanx))

func test_counter_logs_the_attackers_phalanx():
	var att = mk("foot", Vector2i(3, 0)); mk("foot", Vector2i(2, 0))
	s.attack(att, mk("tiger", Vector2i(4, 0), 1))
	eq(s.log[-1].type, "counter")
	near(s.log[-1].phalanx, 0.1); near(s.log[-2].phalanx, 0.0)

# A unit that is an officer's, so it gains experience.
func officer(cls: String, cell: Vector2i, side := 0, troops := 500) -> Unit:
	var u := mk(cls, cell, side, troops)
	u.officer = "o%d" % s.units.size()
	return u

func test_exp_for_attack_down_and_buff():
	var att := officer("foot", Vector2i(3, 0))
	var foe := officer("foot", Vector2i(4, 0), 1)
	s.attack(att, foe)
	eq(att.exp, 10); eq(foe.exp, 0, "no experience for the enemy or for a counter")
	att.acted = false; foe.troops = 1
	s.attack(att, foe)
	eq(att.exp, 40, "30 in place of 10")
	var scholar := officer("scholar", Vector2i(0, 2))
	mk("foot", Vector2i(1, 2))
	s.scholar_buff(scholar)
	eq(scholar.exp, 10, "for cheering someone")
	var nameless := mk("foot", Vector2i(6, 0))
	s.attack(nameless, mk("foot", Vector2i(7, 0), 1))
	eq(nameless.exp, 0)

func test_level_up_carries_over():
	var att := officer("foot", Vector2i(3, 0))
	att.exp = 95; att.troops = 300
	var res = s.attack(att, mk("tiger", Vector2i(4, 0), 1))
	eq(att.exp, 5); eq(att.level, 6); eq(att.max_troops, 520)
	eq(att.troops, mini(300 - res.counter + 20, 520))
	eq(s.log.map(func(e): return e.type), ["attack", "counter", "level"])
	eq(s.log[-1].unit, att)
	var twice := officer("foot", Vector2i(3, 2))
	twice.exp = 190
	s.attack(twice, mk("foot", Vector2i(4, 2), 1, 1))
	eq(twice.level, 7); eq(twice.exp, 20); eq(twice.max_troops, 540); eq(twice.troops, 540)

func test_dead_unit_levels_without_troops():
	var att := officer("foot", Vector2i(3, 0), 0, 1)
	att.exp = 95
	s.attack(att, mk("tiger", Vector2i(4, 0), 1))
	eq(att.level, 6); eq(att.exp, 5); eq(att.troops, 0); ok(not att.alive())

func test_goal_bonus_only_for_reach_and_survive():
	var a := officer("foot", Vector2i(3, 0))
	var foe := mk("foot", Vector2i(4, 0), 1, 1)
	s.attack(a, foe)
	eq(s.result, 1); eq(s.goal_bonus(), [] as Array[Unit]); eq(a.exp, 30)
	before_each()
	a = officer("foot", Vector2i(3, 0))
	var gone := officer("foot", Vector2i(3, 1), 0, 0)
	var nameless := mk("foot", Vector2i(3, 2))
	foe = officer("foot", Vector2i(6, 0), 1)
	gone.exp = 60
	s.win = {"type": "survive", "turn": 1}
	eq(s.goal_bonus(), [] as Array[Unit], "not before the battle is won")
	s.end_phase(); s.end_phase()
	eq(s.result, 1)
	eq(s.goal_bonus(), [gone] as Array[Unit])
	eq([a.exp, gone.exp, gone.level, gone.troops, nameless.exp, foe.exp], [50, 10, 6, 0, 0, 0])
	eq(s.goal_bonus(), [] as Array[Unit])
	eq([a.exp, gone.exp], [50, 10], "given once")

func _chiyang(officers := {}) -> BattleState:
	return BattleState.load_battle(FileAccess.get_file_as_string("res://data/maps/chiyang.txt"),
			FileAccess.get_file_as_string("res://data/maps/chiyang.json"), R, 1, officers)

func test_officer_levels_apply_on_load():
	var b := _chiyang({"geunchogo": {"level": 10, "exp": 40}})
	var king: Unit = b.units[0]
	eq([king.level, king.exp, king.max_troops, king.troops], [10, 40, 640, 640])
	var prince: Unit = b.units[1]
	eq([prince.level, prince.exp, prince.max_troops, prince.troops], [6, 0, 500, 500])
	king = _chiyang().units[0]
	eq([king.level, king.troops, king.exp], [8, 600, 0])

func test_officer_records():
	var b := _chiyang({"geunchogo": {"level": 10, "exp": 40}})
	b.units[1].troops = 0
	var records := b.officer_records()
	eq(records.keys(), ["geunchogo", "geungusu", "makgohae", "mongnageunja", "geochil", "goheung", "haeru", "aji"])
	eq(records.geunchogo, {"level": 10, "exp": 40})
