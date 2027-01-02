extends "res://tests/t.gd"

func test_battle_round_trip():
	var R := RulesData.load_default()
	var txt := FileAccess.get_file_as_string("res://data/maps/chiyang.txt")
	var s := BattleState.load_battle(txt, FileAccess.get_file_as_string("res://data/maps/chiyang.json"), R, 3)
	var u := s.units[0]
	var to: Vector2i = s.move_range(u).keys().filter(func(c): return c != u.cell)[0]
	s.move(u, to); s.finish(u)
	s.units[1].troops = 123
	s.units[1].buff_turn = 2
	s.flag_fallen[1] = true
	s.rng.randi()
	s.turn = 7
	s.phase = 1
	s.result = -1
	s.fired = ["x"] as Array[String]
	s.win = {"type": "defeat_all"}
	s.units[0].exp = 40
	var back := BattleState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())), txt, R,
			FileAccess.get_file_as_string("res://data/maps/chiyang.json"))
	eq(back.to_dict(), s.to_dict())
	ok(back.units[0].acted); eq(back.units[1].troops, 123)
	eq(back.units.filter(func(x): return x.hidden).size(), s.units.filter(func(x): return x.hidden).size())
	eq(back.units.size(), s.units.size())
	# Read from the script, so a field added to Unit but not to the save fails here.
	for i in s.units.size():
		for p in s.units[i].get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				eq(back.units[i].get(p.name), s.units[i].get(p.name), p.name)
	eq(back.rng.seed, s.rng.seed)
	eq(back.rng.randi(), s.rng.randi(), "same dice after loading")

# A battle save made before conditions, officers and experience were saved.
static func old_save(s: BattleState) -> Dictionary:
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	for key in ["win", "lose", "victory", "defeat", "fired"]:
		d.erase(key)
	for entry: Dictionary in d.units:
		entry.erase("officer")
		entry.erase("exp")
	return d

func test_old_battle_save_loads():
	var R := RulesData.load_default()
	var txt := FileAccess.get_file_as_string("res://data/maps/chiyang.txt")
	var json := FileAccess.get_file_as_string("res://data/maps/chiyang.json")
	var d := old_save(BattleState.load_battle(txt, json, R, 3))
	ok(BattleState.valid_dict(d))
	var back := BattleState.from_dict(d, txt, R, json)
	ok(back != null)
	eq(back.win, JSON.parse_string(json).win)
	eq(back.lose, JSON.parse_string(json).lose)
	eq(back.victory_text, "고구려 왕 고국원왕을 물리치거나 적을 모두 무찌른다")
	eq(back.defeat_text, "근초고왕이 물러나거나 20턴이 지난다")
	eq(back.fired, [] as Array[String])
	eq(back.units[0].officer, "geunchogo"); eq(back.units[0].exp, 0)
	eq(back.units[5].officer, "goheung"); eq(back.units[8].officer, "")

func test_bad_saved_talk_loads_nothing():
	var R := RulesData.load_default()
	var txt := FileAccess.get_file_as_string("res://data/maps/chiyang.txt")
	var json := FileAccess.get_file_as_string("res://data/maps/chiyang.json")
	var d := BattleState.load_battle(txt, json, R, 3).to_dict().duplicate(true)
	d.lose = {"type": "turn_over", "turn": 20, "talk": [5]}
	ok(BattleState.from_dict(d, txt, R, json) == null)

func test_bad_optional_keys_rejected():
	var good := BattleState.load_battle(FileAccess.get_file_as_string("res://data/maps/chiyang.txt"),
			FileAccess.get_file_as_string("res://data/maps/chiyang.json"), RulesData.load_default(), 3).to_dict()
	ok(BattleState.valid_dict(good))
	for bad in [["exp", "a"], ["officer", 3]]:
		var d := good.duplicate(true)
		d.units[0][bad[0]] = bad[1]
		ok(not BattleState.valid_dict(d), str(bad))
	for exp_value in [-1, 100, 40.5]:
		var d := good.duplicate(true)
		d.units[0].exp = exp_value
		ok(not BattleState.valid_dict(d), "exp %s" % exp_value)
	for cond in [{"any": 5}, {"all": [3]}, {"type": "nothing"}, {"type": 5}, {"type": "turn_over"},
			{"type": "turn_over", "turn": "x"}, {"type": "turn", "turn": 2, "phase": "x"}, {"type": "reach"},
			{"type": "reach", "units": ["geunchogo"], "cells": [[1]]}, {"type": "defeat", "units": "geunchogo"},
			{"type": "defeat", "units": [1]}, {"type": "count"}, {"type": "count", "side": 1, "at_most": "x"},
			{"type": "defeat_all", "side": "x"}, {"type": "defeat_all", "talk": 1},
			{"any": [{"all": [{"type": "survive"}]}]},
			{"type": "count", "side": 1, "at_leats": 3}, {"type": "defeat", "units": [], "unit": "a"},
			{"type": "defeat_all", "sides": 1}, {"type": "reach", "units": [], "cells": [], "cell": [1, 2]},
			{"type": "survive", "turn": 2, "phase": 1}, {"type": "turn_over", "turn": 2, "turns": 3},
			{"type": "turn", "turn": 2, "phas": 1}, {"any": [{"type": "defeat_all", "tlak": []}]},
			{"type": "defeat_all", "talk": [5]},
			{"type": "defeat_all", "talk": [{"who": "geunchogo", "text": "…"}]},
			{"type": "defeat_all", "talk": [{"cmd": "say", "text": "…"}]},
			{"type": "defeat_all", "talk": [{"cmd": "say", "who": 1, "text": "…"}]},
			{"type": "defeat_all", "talk": [{"cmd": "say", "who": "geunchogo"}]},
			{"type": "defeat_all", "talk": [{"cmd": "narrate", "text": 1}]}]:
		for key in ["win", "lose"]:
			var d := good.duplicate(true)
			d[key] = cond
			ok(not BattleState.valid_dict(d), key + " " + str(cond))
	for cond in [{}, {"type": "count", "side": 1, "at_least": 2}, {"type": "turn", "turn": 2},
			{"all": [{"type": "reach", "units": ["geunchogo"], "cells": [[1, 2]]}, {"any": []}]},
			{"type": "count", "side": 1, "at_most": 2, "talk": [{"cmd": "narrate", "text": "…", "over": true}]}]:
		var d := good.duplicate(true)
		d.win = cond
		ok(BattleState.valid_dict(d), str(cond))
	for bad in [["fired", "x"], ["fired", [1]], ["win", []], ["lose", 2], ["victory", 1], ["defeat", {}]]:
		var d := good.duplicate(true)
		d[bad[0]] = bad[1]
		ok(not BattleState.valid_dict(d), str(bad))
