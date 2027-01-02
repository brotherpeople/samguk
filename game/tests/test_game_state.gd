extends "res://tests/t.gd"

const START_LEVELS := {"geunchogo": 8, "geungusu": 6, "makgohae": 6, "goheung": 5, "aji": 5,
		"mongnageunja": 6, "geochil": 6, "haeru": 6, "sao": 5, "gukji": 5}
const START_EXP := {"geunchogo": 0, "geungusu": 0, "makgohae": 0, "goheung": 0, "aji": 0,
		"mongnageunja": 0, "geochil": 0, "haeru": 0, "sao": 0, "gukji": 0}

var items: Dictionary

func before_each():
	items = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))

func test_new_game_starts_with_equipment():
	var s := GameState.new_game(items)
	eq(s.gold, 500)
	eq(s.equip, {"geunchogo": "hwandu", "geungusu": "gangcheol", "makgohae": "cheolgap", "goheung": "jukgan",
			"aji": "gajuksin", "mongnageunja": "soetugu", "geochil": "yongbineul"})
	eq(s.scene, "prologue")
	eq(s.city, "hanseong")
	eq(s.player_cell, Vector2i(-1, -1), "the scene's default")
	eq(s.open_cities, [] as Array[String])
	eq([s.chapter, s.place], ["제3장 붉은 깃발을 꺾어라", "한성"])
	for id in s.officers:
		eq(s.bag[id], [] as Array[String], id)

func test_buy():
	var s := GameState.new_game(items)
	eq(Shop.buy(s, items, "tangyak", "makgohae"), "ok")
	eq(s.gold, 350); eq(s.bag["makgohae"], ["tangyak"] as Array[String])
	eq(Shop.buy(s, items, "cheolgap", "makgohae"), "not_sold", "no equipment in shops")
	eq(Shop.buy(s, items, "nothing", "makgohae"), "not_sold", "unknown id")
	for i in 3: Shop.buy(s, items, "yakcho", "makgohae")
	eq(Shop.buy(s, items, "yakcho", "makgohae"), "full")
	s.gold = 10
	eq(Shop.buy(s, items, "yakcho", "goheung"), "no_gold"); eq(s.gold, 10)

func test_state_round_trip():
	var s := GameState.new_game(items)
	s.player_cell = Vector2i(4, 9); Shop.buy(s, items, "takju", "geunchogo")
	s.open_cities.append("chiyang")
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	eq(back.to_dict(), s.to_dict())
	eq(GameState.from_dict({"gold": 3}), null, "missing keys")

func test_save_store_missing_and_broken():
	var dir := "user://test_saves/"
	DirAccess.make_dir_recursive_absolute(dir)
	var store := SaveStore.new(dir)
	DirAccess.remove_absolute(dir + "save_1.json")
	eq(store.read(1), {}); eq(store.summary(1), "비어 있음")
	var f := FileAccess.open(dir + "save_2.json", FileAccess.WRITE); f.store_string("{broken"); f.close()
	eq(store.read(2), {})
	store.write(0, {"meta": {"chapter": "제3장 치양", "place": "한성 마을", "time": "2026-12-29 14:05"}})
	eq(store.summary(0), "제3장 치양 / 한성 마을 / 2026-12-29 14:05")

func test_settings_default_when_missing():
	var st := Settings.load_from("user://no_such_settings.json")
	eq(st.speed, 1); ok(st.sfx)

func test_settings_save_and_broken():
	var dir := "user://test_saves/"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "settings.json"
	var st := Settings.new()
	st.speed = 2
	st.sfx = false
	st.save(path)
	var back := Settings.load_from(path)
	eq(back.speed, 2); ok(not back.sfx)
	var f := FileAccess.open(path, FileAccess.WRITE); f.store_string("[1"); f.close()
	var broken := Settings.load_from(path)
	eq(broken.speed, 1); ok(broken.sfx)

func test_old_save_without_flags_loads():
	var d := GameState.new_game(items).to_dict()
	d.erase("flags")
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(d)))
	ok(back != null)
	if back != null:
		eq(back.flags, [] as Array[String])

func test_flags_round_trip():
	var s := GameState.new_game(items)
	eq(s.flags, [] as Array[String])
	s.flags.append("refugees")
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	eq(back.flags, ["refugees"] as Array[String])

func test_bad_flags_rejected():
	var d := GameState.new_game(items).to_dict()
	for bad in [["refugees", 1], "refugees", null]:
		d["flags"] = bad
		eq(GameState.from_dict(d), null, str(bad))

func test_new_game_copies_start_levels():
	var s := GameState.new_game(items)
	eq(s.levels, START_LEVELS)
	eq(s.exp, START_EXP)

func test_levels_round_trip():
	var s := GameState.new_game(items)
	s.take_officers({"geunchogo": {"level": 10, "exp": 42}})
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	eq(back.levels, s.levels)
	eq(back.exp, s.exp)
	eq(back.officer_records().geunchogo, {"level": 10, "exp": 42, "equip": "hwandu"})
	eq(back.officer_records().goheung, {"level": 5, "exp": 0, "equip": "jukgan"})

func test_old_save_gets_start_levels():
	var d := GameState.new_game(items).to_dict()
	d.erase("levels")
	d.erase("exp")
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(d)))
	ok(back != null)
	if back != null:
		eq(back.levels, START_LEVELS)
		eq(back.exp, START_EXP)

func test_bad_levels_rejected():
	var good := GameState.new_game(items).to_dict()
	for bad in [["levels", 0], ["levels", "8"], ["exp", -1], ["exp", 100]]:
		var d: Dictionary = good.duplicate(true)
		d[bad[0]]["geunchogo"] = bad[1]
		eq(GameState.from_dict(d), null, str(bad))
	for key in ["levels", "exp"]:
		var d: Dictionary = good.duplicate(true)
		d[key] = []
		eq(GameState.from_dict(d), null, key)

func test_set_flag():
	var s := GameState.new_game(items)
	s.set_flag("refugees", true)
	s.set_flag("refugees", true)
	eq(s.flags, ["refugees"] as Array[String])
	s.set_flag("refugees", false)
	eq(s.flags, [] as Array[String])
