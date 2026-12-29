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
	var back := BattleState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())), txt, R)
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
