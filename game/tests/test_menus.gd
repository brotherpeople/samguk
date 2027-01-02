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
	ok(not g.read_slot(1))

func test_a_city_that_is_not_on_the_map_is_refused():
	var good: Dictionary = GameState.new_game(_game().items).to_dict()
	ok(GameState.from_dict(good) != null)
	for bad: Array in [["city", "atlantis"], ["open_cities", ["hanseong", "atlantis"]]]:
		var d: Dictionary = good.duplicate(true)
		d[bad[0]] = bad[1]
		eq(GameState.from_dict(d), null, str(bad))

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
		ok(not g.read_slot(1), str(data))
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
	ok(g.store.summary(2).begins_with("제3장 붉은 깃발을 꺾어라 / 한성 / "), g.store.summary(2))
	var battle := BattleState.load_battle(FileAccess.get_file_as_string("res://data/maps/chiyang.txt"),
		FileAccess.get_file_as_string("res://data/maps/chiyang.json"), RulesData.load_default(), 5)
	g.save(2, {"map": "chiyang", "win": "chiyang_after", "state": battle.to_dict()})
	ok(g.read_slot(2))
	eq(g.battle_dict.win, "chiyang_after")
	g.new_game_state_only()
	eq(g.battle_dict, {}, "a new game drops the loaded battle")

func test_fullscreen_is_kept():
	var path := "user://test_tmp/settings.json"
	var st := Settings.new(); st.fullscreen = true; st.save(path)
	ok(Settings.load_from(path).fullscreen)
	var f := FileAccess.open(path, FileAccess.WRITE); f.store_string('{"speed": 2, "sfx": false}'); f.close()
	var old := Settings.load_from(path)
	ok(not old.fullscreen, "a file from before the option")
	eq(old.speed, 2); ok(not old.sfx)

func test_toggle_fullscreen_saves_and_applies():
	var g := _game()
	var applied := []
	g.apply_window = func(full: bool): applied.append(full)
	ok(g.toggle_fullscreen())
	ok(g.settings.fullscreen)
	ok(Settings.load_from(g.settings_path).fullscreen)
	ok(g.toggle_fullscreen())
	ok(not Settings.load_from(g.settings_path).fullscreen)
	eq(applied, [true, false])

func test_saved_fullscreen_is_applied_at_start():
	var g := _game()
	var applied := []
	g.apply_window = func(full: bool): applied.append(full)
	g._ready()
	eq(applied, [], "a window stays as the project opens it")
	g.settings.fullscreen = true
	g._ready()
	eq(applied, [true])

func test_the_screen_line_reads_as_what_it_will_do():
	var g := _game()
	var applied := []
	g.apply_window = func(full: bool): applied.append(full)
	for in_battle in [false, true]:
		var menu := FuncMenu.new()
		var list: ListMenu = menu.list
		var run := func(): await menu.open(in_battle)
		run.call()
		ok("전체 화면" in list.lines and not "창 모드" in list.lines)
		list.right_click()
		menu.free()
	var menu := FuncMenu.new()
	var list: ListMenu = menu.list
	var run := func(): await menu.open_system()
	run.call()
	eq(list.lines, ["속도", "효과음 끄기", "전체 화면", "제목으로"] as Array[String])
	list.click_line(2)
	eq(list.lines, ["속도", "효과음 끄기", "창 모드", "제목으로"] as Array[String], "the menu stays up")
	list.click_line(2)
	eq(list.lines[2], "전체 화면")
	eq(applied, [true, false])
	list.right_click()
	menu.free()

func test_func_menu_choices():
	var g := _game()
	g.store = SaveStore.new(DIR)
	var menu := FuncMenu.new()
	var list: ListMenu = menu.list
	var got := []
	var run := func(in_battle: bool): got.append(await menu.open(in_battle))
	run.call(true)
	eq(list.lines.size(), 8)
	list.click_line(0)
	run.call(true)
	list.click_line(1)
	run.call(false)
	eq(list.lines.size(), 6, "no end turn or conditions in a story scene")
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
	list.click_line(4)  # load
	list.click_line(0)  # empty: nothing happens but the sound
	eq(sounds, ["blocked"])
	eq(got, [])
	eq(list.lines.size(), 3, "still on the slots")
	list.right_click()
	list.click_line(3)  # save
	list.click_line(0)
	eq(menu.ask.question, "", "an empty slot: nothing to ask")
	eq(menu.ask.message, "저장했습니다")
	eq(got, [], "until the notice is passed")
	menu.ask.answer(false)
	eq(got, ["saved"])
	eq(sounds, ["blocked", "accept"])
	ok(g.store.summary(0) != "비어 있음")
	menu.free()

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
		if path == "battle":  # a new battle waits on the sortie screen unless told who goes
			var going: Array[String] = ["geunchogo"]
			v.begin(going)
		Engine.get_main_loop().root.add_child(v)
		var menu: FuncMenu = v.get("func_menu" if path == "battle" else "_func")
		var fx: Fx = v.get("fx" if path == "battle" else "_fx")
		ok(menu.sound.is_connected(fx.sound), path)
		ok(menu.fx == fx, path + " goes dark before the menu leaves")
		v.queue_free()

# A folder that does not exist: nothing can be written there.
const NOWHERE := "user://test_tmp/no_such_dir/"

func _frames(n: int) -> void:
	for i in n:
		await Engine.get_main_loop().physics_frame

func _world() -> WorldView:
	var v: WorldView = load("res://view/world.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	return v

func test_a_save_that_cannot_be_written_is_refused_and_the_screen_stays_usable():
	var g := _game()
	g.store = SaveStore.new(NOWHERE)
	ok(not g.save(0, {}))
	var v := _world()
	var sounds := []
	v._func.sound.connect(func(key): sounds.append(key))
	v._on_button("저장")
	v._func.list.click_line(0)  # save
	v._func.list.click_line(0)
	eq(sounds, ["blocked"])
	eq(v._func.list.lines.size(), 3, "still on the slots")
	v._func.list.right_click()
	eq(v._func.list.lines.size(), 2, "back to the menu")
	v._func.list.right_click()
	ok(not v.busy())
	v.queue_free()

func test_settings_that_cannot_be_written_only_sound():
	var g := _game()
	g.settings_path = NOWHERE + "settings.json"
	ok(not g.set_speed(2))
	ok(not g.toggle_sfx())
	var v := _world()
	var sounds := []
	v._func.sound.connect(func(key): sounds.append(key))
	v._on_button("시스템")
	v._func.list.click_line(1)  # sound on or off
	eq(sounds, ["blocked"])
	v._func.list.click_line(0)  # speed
	v._func.list.click_line(0)
	eq(sounds, ["blocked", "blocked"])
	v._func.list.right_click()
	ok(not v.busy())
	v.queue_free()

# A slot of each kind goes to its own screen, after the screen went dark and with input locked.
func test_menu_load_goes_dark_and_then_to_the_saved_screen():
	var g := _game()
	var battle := BattleState.load_battle(FileAccess.get_file_as_string("res://data/maps/chiyang.txt"),
		FileAccess.get_file_as_string("res://data/maps/chiyang.json"), RulesData.load_default(), 5)
	for case in [["hanseong_town", {}, "res://view/scene.tscn"], [g.WORLD, {}, "res://view/world.tscn"],
			["chiyang_camp", {"map": "chiyang", "win": "chiyang_after", "state": battle.to_dict()},
					"res://view/battle.tscn"]]:
		g.new_game_state_only()
		g.state.scene = case[0]
		g.state.player_cell = Vector2i(5, 5)
		g.save(0, case[1])
		g.new_game_state_only()
		g.last_change = ""
		var v := _world()
		v._on_button("저장")
		v._func.list.click_line(1)  # load
		v._func.list.click_line(0)
		eq(g.last_change, "", "not before it is dark: " + case[0])
		ok(v.busy())
		await _frames(40)
		eq(g.last_change, case[2])
		eq(v._fx.level, Fx.LEVELS.size() - 1)
		ok(v.busy(), "stays locked")
		eq(g.state.scene, case[0])
		if case[0] == "hanseong_town":
			eq(g.state.player_cell, Vector2i(5, 5))
		if not case[1].is_empty():
			eq(g.pending_win, "chiyang_after")
		v.free()

func test_menu_quit_goes_dark_first():
	var g := _game()
	var v := _world()
	v._on_button("시스템")
	v._func.list.click_line(3)  # quit
	ok(v._func.ask.question != "", "asks first")
	v._func.ask.answer(true)
	eq(g.last_change, "")
	ok(v.busy())
	await _frames(40)
	eq(g.last_change, "res://view/title.tscn")
	eq(v._fx.level, Fx.LEVELS.size() - 1)
	v.queue_free()

func test_title_goes_dark_before_a_new_game_or_a_load():
	var g := _game()
	g.state.scene = g.WORLD
	g.save(0, {})
	for case in [[0, "res://view/scene.tscn"], [1, "res://view/world.tscn"]]:
		g.last_change = ""
		var title: Node2D = load("res://view/title.tscn").instantiate()
		Engine.get_main_loop().root.add_child(title)
		await _frames(40)
		title.list.click_line(case[0])
		if case[0] == 1:
			title.list.click_line(0)
		eq(g.last_change, "", "not before it is dark")
		await _frames(40)
		eq(g.last_change, case[1])
		eq(title.fx.level, Fx.LEVELS.size() - 1)
		title.free()

func test_saving_over_a_save_asks_first():
	var g := _game()
	DirAccess.make_dir_recursive_absolute(DIR)
	g.store = SaveStore.new(DIR)
	g.new_game_state_only()
	g.state.gold = 111
	g.save(0, {})
	g.state.gold = 222
	var menu := FuncMenu.new()
	var list: ListMenu = menu.list
	var got := []
	var run := func(): got.append(await menu.open_save())
	run.call()
	list.click_line(0)  # save
	list.click_line(0)
	eq(menu.ask.question, "덮어쓰시겠습니까?")
	menu.ask.answer(false)
	eq(int(g.store.read(0).state.gold), 111, "아니오 keeps it")
	eq(list.lines.size(), 3, "back on the slots")
	list.click_line(0)
	menu.ask.answer(true)
	eq(int(g.store.read(0).state.gold), 222)
	eq(menu.ask.message, "저장했습니다")
	menu.ask.answer(false)
	eq(got, ["saved"])
	menu.free()

func test_going_to_the_title_asks_first():
	var g := _game()
	for system in [false, true]:
		var menu := FuncMenu.new()
		var list: ListMenu = menu.list
		var got := []
		var run := func():
			if system:
				got.append(await menu.open_system())
			else:
				got.append(await menu.open(false))
		run.call()
		var at := list.lines.find("제목으로")
		ok(at >= 0, str(list.lines))
		g.last_change = ""
		list.click_line(at)
		eq(menu.ask.question, "제목 화면으로 돌아갑니다.\n저장하지 않은 진행은 사라집니다.\n괜찮습니까?")
		ok(AskBox.box_for(menu.ask.question).size.x >= 272 + 16, "the words fit")
		menu.ask.answer(false)
		eq([got, g.last_change], [[], ""], "아니오: back to the menu")
		eq(list.lines.find("제목으로"), at)
		list.click_line(at)
		menu.ask.answer(true)
		eq([got, g.last_change], [["quit"], "res://view/title.tscn"])
		menu.free()
