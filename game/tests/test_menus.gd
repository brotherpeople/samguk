extends "res://tests/t.gd"

const DIR := "user://test_saves/"

func _game() -> Node:
	return Engine.get_main_loop().root.get_node("Game")

func _write(slot: int, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	SaveStore.new(DIR).write(slot, data)

func test_list_menu_swallows_clicks_and_skips_disabled():
	var m := ListMenu.new()
	m.open(["가", "나", "다"] as Array[String], Vector2i(10, 10), [1] as Array[int])
	var got := []
	m.chosen.connect(func(i): got.append(i))
	m.click_line(1); eq(got, [], "disabled line")
	m.click_line(2); eq(got, [2])
	m.open(["가"] as Array[String], Vector2i(10, 10))
	m.right_click(); eq(got, [2, -1])
	m.free()

func test_list_menu_mouse_position():
	var m := ListMenu.new()
	m.open(["가", "나"] as Array[String], Vector2i(10, 10))
	eq(m.line_at(Vector2(20, 19)), 0)
	eq(m.line_at(Vector2(20, 38)), 1, "20 px a line")
	eq(m.line_at(Vector2(20, 12)), -1, "the frame")
	ok(m.box().has_point(Vector2(12, 12)))
	m.open(["긴 줄 하나"] as Array[String], Vector2i(630, 395))
	ok(Rect2(0, 0, 640, 400).encloses(m.box()), "kept on screen")
	m.free()

func test_list_menu_takes_real_mouse_events():
	var root: Window = Engine.get_main_loop().root
	var m := ListMenu.new()
	root.add_child(m)
	var got := []
	m.chosen.connect(func(i): got.append(i))
	var press := func(button: MouseButton, at: Vector2):
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = true
		event.position = at
		root.push_input(event, true)
	m.open(["가", "나"] as Array[String], Vector2i(10, 10))
	press.call(MOUSE_BUTTON_LEFT, Vector2(20, 40))
	ok(root.is_input_handled(), "nothing behind the list gets the click")
	m.open(["가"] as Array[String], Vector2i(10, 10))
	press.call(MOUSE_BUTTON_LEFT, Vector2(300, 300))
	m.open(["가"] as Array[String], Vector2i(10, 10))
	press.call(MOUSE_BUTTON_RIGHT, Vector2(20, 20))
	eq(got, [1, -1, -1])
	m.free()

func test_speed_steps():
	var g := _game()
	var keep: int = g.settings.speed
	for i in 3:
		g.settings.speed = i
		eq(g.move_px(), [2, 4, 8][i]); eq(g.iso_step(), Iso.step_px(i))
	g.settings.speed = keep

func test_speed_is_kept():
	var path := "user://test_settings.json"
	var st := Settings.new(); st.speed = 2; st.sfx = false; st.save(path)
	var back := Settings.load_from(path)
	eq(back.speed, 2); ok(not back.sfx)

func test_load_empty_slot_does_nothing():
	var g := _game()
	g.store = SaveStore.new(DIR)
	DirAccess.remove_absolute(DIR + "save_1.json")
	ok(not g.load_slot(1))

func test_load_broken_slot_does_nothing():
	var g := _game()
	g.store = SaveStore.new(DIR)
	g.new_game_state_only()
	var before: GameState = g.state
	var good: Dictionary = before.to_dict()
	var broken := [{}, {"state": good}, {"state": 3, "battle": {}}, {"state": good, "battle": []},
		{"state": good, "battle": {"map": "chiyang"}},
		{"state": good, "battle": {"map": "chiyang", "win": "x", "state": {"turn": 1}}}]
	for bad: Array in [["gold", null], ["player_cell", []], ["bag", 3], ["officers", [1]],
			["equip", []], ["scene", null], ["open_cities", "x"], ["bag", {}]]:
		var d: Dictionary = good.duplicate(true)
		d[bad[0]] = bad[1]
		eq(GameState.from_dict(d), null, str(bad))
		broken.append({"state": d, "battle": {}})
	for data: Dictionary in broken:
		_write(1, data)
		ok(not g.load_slot(1), str(data))
	ok(g.state == before, "state untouched")
	eq(g.battle_dict, {})

func test_save_then_read_slot():
	var g := _game()
	DirAccess.make_dir_recursive_absolute(DIR)
	g.store = SaveStore.new(DIR)
	g.new_game_state_only()
	g.state.gold = 123
	g.save(2, {})
	g.new_game_state_only()
	ok(g.read_slot(2))
	eq(g.state.gold, 123); eq(g.battle_dict, {})
	ok(g.store.summary(2).begins_with("제3장 치양 / 한성 / "), g.store.summary(2))
	var battle := BattleState.load_battle(FileAccess.get_file_as_string("res://data/maps/chiyang.txt"),
		FileAccess.get_file_as_string("res://data/maps/chiyang.json"), RulesData.load_default(), 5)
	g.save(2, {"map": "chiyang", "win": "chiyang_after", "state": battle.to_dict()})
	ok(g.read_slot(2))
	eq(g.battle_dict.win, "chiyang_after")
	g.new_game_state_only()
	eq(g.battle_dict, {}, "a new game drops the loaded battle")

func test_func_menu_choices():
	var g := _game()
	g.store = SaveStore.new(DIR)
	var menu := FuncMenu.new()
	var list: ListMenu = menu.list
	var got := []
	var run := func(in_battle: bool): got.append(await menu.open(in_battle))
	run.call(true)
	eq(list.lines.size(), 7)
	list.click_line(0)
	run.call(true)
	list.click_line(1)
	run.call(false)
	eq(list.lines.size(), 5, "no end turn or conditions in a story scene")
	list.right_click()
	eq(got, ["end_turn", "conditions", ""])
	menu.free()

func test_func_menu_save_and_empty_load():
	var g := _game()
	DirAccess.make_dir_recursive_absolute(DIR)
	DirAccess.remove_absolute(DIR + "save_0.json")
	g.store = SaveStore.new(DIR)
	g.new_game_state_only()
	var menu := FuncMenu.new()
	var list: ListMenu = menu.list
	var got := []
	var sounds := []
	menu.sound.connect(func(key): sounds.append(key))
	var run := func(): got.append(await menu.open(false))
	run.call()
	list.click_line(3)  # load
	list.click_line(0)  # empty: nothing happens but the sound
	eq(sounds, ["blocked"])
	eq(got, [])
	eq(list.lines.size(), 3, "still on the slots")
	list.right_click()
	list.click_line(2)  # save
	list.click_line(0)
	eq(got, ["saved"])
	eq(sounds, ["blocked", "accept"])
	ok(g.store.summary(0) != "비어 있음")
	menu.free()

func test_frame_icons():
	eq(FrameUi.icon_at(FrameUi.icon_rect(0).get_center()), "officers")
	eq(FrameUi.icon_at(FrameUi.icon_rect(3).get_center()), "func")
	eq(FrameUi.icon_at(FrameUi.icon_rect(1).get_center()), "", "items are off")
	eq(FrameUi.icon_at(FrameUi.icon_rect(2).get_center()), "", "map is off")
	ok(FrameUi.PANEL.encloses(FrameUi.icon_rect(3)))

func test_title_empty_load_is_heard():
	var title: Node2D = load("res://view/title.tscn").instantiate()
	Engine.get_main_loop().root.add_child(title)
	for i in 40:
		await Engine.get_main_loop().physics_frame
	title.list.click_line(1)  # load
	title.list.click_line(0)  # empty
	ok(title.fx._players.any(func(p): return p.stream == Fx.SOUNDS.blocked))
	title.queue_free()

# Each screen plays what its menu asks for.
func test_screens_play_the_menu_sounds():
	for path in ["scene", "world", "battle"]:
		var v: Node = load("res://view/%s.tscn" % path).instantiate()
		v.set("no_scene_change", true)
		Engine.get_main_loop().root.add_child(v)
		var menu: FuncMenu = v.get("func_menu" if path == "battle" else "_func")
		var fx: Fx = v.get("fx" if path == "battle" else "_fx")
		ok(menu.sound.is_connected(fx.sound), path)
		v.queue_free()
