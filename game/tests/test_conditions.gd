extends "res://tests/t.gd"

const MAP := "gggggg\ngggggg\ngggggg"
const YES := {"type": "turn", "turn": 1}
const NO := {"type": "turn", "turn": 99}

var R
var s

func before_each():
	R = RulesData.load_default()
	s = BattleState.load_battle(MAP, '{"units": []}', R, 1)

func mk(id: String, side: int, cell: Vector2i, troops := 100) -> Unit:
	var u := Unit.new()
	u.id = id; u.side = side; u.cell = cell; u.cls = "foot"
	u.nation = "baekje" if side == 0 else "goguryeo"
	u.troops = troops; u.max_troops = 100; u.morale = 70
	s.units.append(u)
	return u

func test_defeat_one_and_many():
	var a = mk("a", 0, Vector2i(0, 0)); var b = mk("b", 0, Vector2i(1, 0))
	var one := {"type": "defeat", "units": ["a"]}
	var both := {"type": "defeat", "units": ["a", "b"]}
	ok(not Conditions.met(one, s))
	a.troops = 0
	ok(Conditions.met(one, s)); ok(not Conditions.met(both, s))
	b.troops = 0
	ok(Conditions.met(both, s))
	ok(not Conditions.met({"type": "defeat", "units": ["nobody"]}, s), "an id not on the map")

func test_defeat_all_skips_hidden():
	mk("a", 0, Vector2i(0, 0))
	var e1 = mk("e1", 1, Vector2i(3, 0))
	var cond := {"type": "defeat_all"}
	ok(not Conditions.met(cond, s))
	e1.troops = 0
	mk("e2", 1, Vector2i(4, 0)).hidden = true
	ok(Conditions.met(cond, s))
	ok(not Conditions.met({"type": "defeat_all", "side": 0}, s))

func test_reach_needs_everyone_alive():
	var cond := {"type": "reach", "units": ["a", "b"], "cells": [[3, 1], [4, 1]]}
	mk("a", 0, Vector2i(3, 1)); var b = mk("b", 0, Vector2i(0, 0))
	ok(not Conditions.met(cond, s))
	b.cell = Vector2i(4, 1)
	ok(Conditions.met(cond, s))
	b.troops = 0
	ok(not Conditions.met(cond, s))
	ok(not Conditions.met({"type": "reach", "units": ["nobody"], "cells": [[3, 1]]}, s), "an id not on the map")

func test_survive_and_turn_over_at_the_end_of_the_enemy_phase():
	var cond := {"type": "survive", "turn": 3}
	s.turn = 3
	ok(not Conditions.met(cond, s), "phase 0")
	s.win = cond
	s.end_phase()
	ok(not Conditions.met(cond, s), "phase 1"); eq(s.result, 0)
	s.end_phase()
	eq(s.result, 1); eq(s.turn, 3)
	before_each()
	s.turn = 3
	s.win = {}
	s.lose = {"type": "turn_over", "turn": 3}
	s.end_phase(); s.end_phase()
	eq(s.result, -1); eq(s.turn, 3)

func test_turn_and_count():
	var cond := {"type": "turn", "turn": 2, "phase": 1}
	for at in [[1, 0, false], [2, 0, false], [2, 1, true], [3, 0, true]]:
		s.turn = at[0]; s.phase = at[1]
		eq(Conditions.met(cond, s), at[2], str(at))
	mk("e1", 1, Vector2i(0, 0)); var e2 = mk("e2", 1, Vector2i(1, 0))
	ok(Conditions.met({"type": "count", "side": 1, "at_least": 2}, s))
	ok(not Conditions.met({"type": "count", "side": 1, "at_most": 1}, s))
	e2.hidden = true
	ok(not Conditions.met({"type": "count", "side": 1, "at_least": 2}, s))
	ok(Conditions.met({"type": "count", "side": 1, "at_most": 1}, s))

func test_any_all_nested():
	ok(Conditions.met({"all": [{"any": [NO, YES]}, YES]}, s))
	ok(not Conditions.met({"all": [{"any": [NO, YES]}, NO]}, s))
	ok(not Conditions.met({}, s))
	eq(Conditions.leaves({"all": [{"any": [NO, YES]}, YES]}).size(), 3)

func test_turn_limit():
	var chiyang: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/chiyang.json"))
	eq(Conditions.turn_limit(chiyang.lose), 20)
	eq(Conditions.turn_limit({"all": [{"type": "survive", "turn": 5},
			{"any": [{"type": "turn_over", "turn": 8}]}]}), 5)
	eq(Conditions.turn_limit({"type": "defeat", "units": ["a"]}), 0)

func test_deciding_lists_true_leaves():
	mk("a", 0, Vector2i(0, 0)); mk("e1", 1, Vector2i(3, 0))
	var late := {"type": "turn_over", "turn": 2, "talk": [{"cmd": "say", "who": "a", "text": "…"}]}
	s.lose = {"any": [{"type": "defeat", "units": ["a"]}, late]}
	s.turn = 2
	s.end_phase(); s.end_phase()
	eq(s.result, -1)
	eq(Conditions.deciding(s.lose, s), [late] as Array[Dictionary])

func test_defeat_beats_victory():
	s.win = {"type": "turn", "turn": 1}
	s.lose = {"type": "turn", "turn": 1}
	s.end_phase()
	eq(s.result, -1)

# Design 4.3's example event, on a map of its own.
const AMBUSH_FLEE := {"id": "ambush_flee",
	"when": {"type": "count", "side": 1, "at_least": 12},
	"talk": [
		{"cmd": "say", "who": "geungusu", "text": "아니…. 이럴 수가…. 복병이…!"},
		{"cmd": "say", "who": "makgohae", "text": "일단 성채로 피신하는 게 좋겠습니다."},
		{"cmd": "say", "who": "geunchogo", "text": "그리하겠네."}],
	"win": {"type": "reach", "units": ["geunchogo"], "cells": [[3, 2], [4, 2]]},
	"lose": {"any": [{"type": "defeat", "units": ["geunchogo"]}, {"type": "turn_over", "turn": 8}]},
	"victory": "근초고왕이 성채에 이른다",
	"defeat": "근초고왕이 물러나거나 8턴이 지난다"}

func _entry(id: String, side: int, x: int, y: int) -> Dictionary:
	return {"id": id, "name": id, "side": side, "nation": "baekje" if side == 0 else "goguryeo",
			"cls": "foot", "cell": [x, y], "might": 60, "lead": 60, "level": 5, "troops": 500}

# Eleven enemies in sight and one that appears on turn 1.
func _event_battle() -> void:
	var units := [_entry("geunchogo", 0, 1, 2), _entry("geungusu", 0, 0, 1), _entry("makgohae", 0, 0, 3)]
	for y in 4:
		units.append(_entry("e6%d" % y, 1, 6, y))
		units.append(_entry("e7%d" % y, 1, 7, y))
	for y in [0, 1, 3]:
		units.append(_entry("e5%d" % y, 1, 5, y))
	var hidden := _entry("ambush", 1, 5, 2)
	hidden.merge({"hidden": true, "appear_turn": 1})
	units.append(hidden)
	var data := {"win": {"type": "defeat_all"}, "lose": {"type": "defeat", "units": ["geunchogo"]},
			"events": [AMBUSH_FLEE], "units": units}
	s = BattleState.load_battle("gggggggg\ngggggggg\ngggggggg\ngggggggg", JSON.stringify(data), R, 1)

func _events() -> Array:
	return s.log.filter(func(e): return e.type == "event")

func test_event_fires_once_and_changes_the_conditions():
	_event_battle()
	eq(s.fired, [] as Array[String])
	s.end_phase()
	eq(s.fired, ["ambush_flee"] as Array[String])
	eq(_events().size(), 1)
	if _events().is_empty():
		return
	eq(_events()[0].id, "ambush_flee"); eq(_events()[0].talk.size(), 3); eq(_events()[0].changed, true)
	eq(s.victory_text, "근초고왕이 성채에 이른다")
	eq(s.defeat_text, "근초고왕이 물러나거나 8턴이 지난다")
	eq(s.win.type, "reach")
	eq(Conditions.turn_limit(s.lose), 8)
	for i in 4:
		s.end_phase()
	eq(_events().size(), 1)

func test_event_reach_wins():
	_event_battle()
	for i in 3:
		s.units[i].officer = s.units[i].id
	s.end_phase(); s.end_phase()
	s.units[2].troops = 0  # makgohae retreats on the way
	s.move(s.units[0], Vector2i(3, 2))
	eq(s.result, 1)
	s.goal_bonus()
	eq(s.units.slice(0, 3).map(func(u): return u.exp), [50, 50, 50])

func test_event_turn_over_8_loses():
	_event_battle()
	for i in 40:
		if s.result == 0:
			s.end_phase()
	eq(s.result, -1); eq(s.turn, 8)

func test_event_comes_before_the_result():
	var boss := {"type": "defeat", "units": ["boss"]}
	var target := _entry("boss", 1, 1, 0)
	target.troops = 1
	var data := {"win": boss, "units": [_entry("a", 0, 0, 0), target, _entry("e", 1, 5, 0)], "events": [
			{"id": "on", "when": boss, "win": {"type": "reach", "units": ["a"], "cells": [[5, 2]]}}]}
	s = BattleState.load_battle(MAP, JSON.stringify(data), R, 1)
	s.attack(s.units[0], s.units[1])
	ok(not s.units[1].alive())
	eq(s.result, 0); eq(_events().size(), 1)

func test_event_without_changes_only_talks():
	s.events = [{"id": "chat", "when": YES, "talk": [{"cmd": "say", "who": "a", "text": "…"}]}]
	var before: Dictionary = s.win
	mk("a", 0, Vector2i(0, 0)); mk("e1", 1, Vector2i(3, 0))
	s.end_phase()
	eq(_events().size(), 1)
	if _events().is_empty():
		return
	eq(_events()[0].changed, false); eq(s.win, before)
