extends "res://tests/t.gd"

func _root() -> Window:
	return Engine.get_main_loop().root

func _game() -> Node:
	return _root().get_node("Game")

func _dev() -> Node:
	return _root().get_node_or_null("Dev")

func before_each() -> void:
	if _dev() != null:
		_dev().enabled = true

# `before` gets the screen before it is in the tree.
func _add(path: String, before := Callable()) -> Node:
	await Engine.get_main_loop().physics_frame  # until then nodes added to the root do not get ready
	var v = load(path).instantiate()
	v.no_scene_change = true
	if before.is_valid():
		before.call(v)
	_root().add_child(v)
	return v

# A battle restored from a save, so there is no opening talk, waiting for the player.
func _battle_view(before := Callable()) -> Node:
	var s := BattleState.load_battle(FileAccess.get_file_as_string("res://data/maps/chiyang.txt"),
			FileAccess.get_file_as_string("res://data/maps/chiyang.json"), RulesData.load_default(), 5)
	_game().pending_win = "chiyang_after"
	_game().battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": s.to_dict()}
	var v := await _add("res://view/battle.tscn", before)
	await until(func(): return v.state == v.State.IDLE, 600, "the player's turn")
	return v

func _scene_view() -> Node:
	var v := await _add("res://view/scene.tscn")
	v.load_scene("test_room")
	await until(func(): return not v.busy(), 600, "the scene to be the player's")
	return v

func _f1() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F1
	event.pressed = true
	_root().push_input(event, true)

# Closes every window until the battle has moved on.
func _to_the_end(v: Node) -> void:
	await until(func():
		v.dialog.next()
		if v.notice._open:
			v.notice._close()
		return v.last_action != "", 900, "the next scene")

# Picks the line that reads `line` in the open dev menu.
func _pick(line: String) -> void:
	var list: ListMenu = _dev().list
	ok(line in list.lines, "no line %s in %s" % [line, list.lines])
	list.click_line(list.lines.find(line))

func test_entries_by_place():
	if _dev() == null:
		ok(false, "no Dev autoload")
		return
	eq(_dev().entries("battle"), ["즉시 승리", "즉시 패배", "적 차례 건너뛰기", "턴 이동", "아군 병력 가득",
			"금 +1000", "장면 고르기"])
	eq(_dev().entries("scene"), ["금 +1000", "장면 고르기"])
	eq(_dev().entries("world"), ["금 +1000", "장면 고르기"])

func test_dev_follows_the_build():
	var fresh: Node = load("res://autoload/dev_menu.gd").new()
	eq(fresh.enabled, OS.is_debug_build())
	fresh.free()

func test_dev_win_runs_the_victory_flow():
	var said := []
	var v := await _battle_view(func(b): b.notice.closed.connect(func(): said.append(b.hud._message)))
	v.no_scene_change = false  # Game only records where it would go
	var gold: int = _game().state.gold
	_f1()
	_pick("즉시 승리")
	await _to_the_end(v)
	ok(v.VICTORY_LINE in said, str(said))
	eq(_game().state.gold, gold + 200)
	eq(_game().last_change, "res://view/scene.tscn")
	eq(_game().state.scene, "chiyang_after")
	v.queue_free()

func test_dev_lose_runs_the_defeat_flow():
	var v := await _battle_view()
	_f1()
	_pick("즉시 패배")
	await until(func(): return v.fx._result.result == -1, 900, "the result screen")
	eq(v.battle.result, -1)
	v.queue_free()

func test_goto_turn_sets_the_turn():
	var v := await _battle_view()
	v.battle.units[1].acted = true
	v.dev_goto_turn(7)
	await until(func(): return v.state == v.State.IDLE, 600, "the player's turn")
	eq([v.battle.turn, v.battle.phase, v.battle.result], [7, 0, 0])
	ok(not v.battle.units[1].acted, "a fresh turn")
	v.dev_goto_turn(20)
	await until(func(): return v.state == v.State.IDLE, 600, "the player's turn")
	v.dev_skip_enemy()  # the 20th enemy turn is over: the limit still counts
	await until(func(): return v.battle.result != 0 and v.state in [v.State.RESULT, v.State.TALK], 900, "the defeat")
	eq(v.battle.result, -1)
	v.queue_free()

func test_turn_picker_takes_the_mouse():
	var v := await _battle_view()
	_f1()
	_pick("턴 이동")
	var picker = _dev().picker
	ok(picker.visible)
	var press := func(at: Vector2):
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		event.position = at
		_root().push_input(event, true)
	press.call(picker.DOWN.get_center())  # below 1 stays 1
	eq(picker.value, 1)
	press.call(picker.UP.get_center())
	press.call(picker.UP.get_center())
	eq(picker.value, 3)
	press.call(picker.OK.get_center())
	await until(func(): return v.state == v.State.IDLE, 600, "the player's turn")
	eq(v.battle.turn, 3)
	ok(not picker.visible)
	v.queue_free()

func test_skip_enemy_leaves_the_field():
	var v := await _battle_view()
	var cells: Array = v.battle.units.map(func(u): return u.cell)
	v.battle.units[1].acted = true
	v.dev_skip_enemy()
	await until(func(): return v.state == v.State.IDLE, 900, "the player's turn")
	eq([v.battle.turn, v.battle.phase], [2, 0])
	eq(v.battle.units.map(func(u): return u.cell), cells, "no enemy moved")
	ok(not v.battle.units[1].acted)
	v.queue_free()

func test_full_troops():
	var v := await _battle_view()
	v.battle.units[0].troops = 5
	v.battle.units[1].troops = 0  # retreated: stays gone
	_f1()
	_pick("아군 병력 가득")
	eq(v.battle.units[0].troops, v.battle.units[0].max_troops)
	eq(v.battle.units[1].troops, 0)
	eq(v.state, v.State.IDLE)
	v.queue_free()

func test_f1_ignored_while_busy():
	var v := await _battle_view()
	v.fx.talk([{"cmd": "say", "who": "geunchogo", "text": "가자"}])
	eq(v.state, v.State.TALK)
	_f1()
	eq(_dev().list.lines.size(), 0)
	v.queue_free()

func test_f1_ignored_during_a_script():
	var v := await _scene_view()
	v.run_script([{"cmd": "wait", "frames": 30}])
	ok(v.busy())
	_f1()
	eq(_dev().list.lines.size(), 0)
	v.queue_free()

func test_dev_menu_off_when_disabled():
	var v := await _battle_view()
	_dev().enabled = false
	_f1()
	eq(_dev().list.lines.size(), 0)
	eq(v.state, v.State.IDLE)
	_dev().enabled = true
	v.queue_free()

func test_open_menu_locks_the_screen_and_closes():
	var v := await _battle_view()
	_f1()
	eq(_dev().list.lines.size(), 7)
	eq(v.state, v.State.MENU)
	ok(not v.cursor.active)
	_dev().list.right_click()
	eq(v.state, v.State.IDLE)
	ok(v.cursor.active)
	_f1()
	_f1()  # again: closed
	eq(_dev().list.lines.size(), 0)
	eq(v.state, v.State.IDLE)
	v.queue_free()

func test_gold_in_a_scene():
	var v := await _scene_view()
	var gold: int = _game().state.gold
	_f1()
	ok(v.busy(), "locked while open")
	_pick("금 +1000")
	eq(_game().state.gold, gold + 1000)
	eq(v._frame._info.gold, gold + 1000, "the panel")
	ok(not v.busy())
	v.queue_free()

func test_gold_on_the_world_map():
	_game().state.scene = "world"
	var v := await _add("res://view/world.tscn")
	var gold: int = _game().state.gold
	_f1()
	ok(v.busy())
	_pick("금 +1000")
	eq(v._frame._info.gold, gold + 1000)
	ok(not v.busy())
	v.queue_free()

func test_scene_picker():
	var v := await _scene_view()
	_f1()
	_pick("장면 고르기")
	var lines: Array = _dev().list.lines.duplicate()
	ok("한성 마을 (hanseong_town)" in lines and "도시 지도" in lines and "치양 전투" in lines, str(lines))
	ok(not lines.any(func(l): return "test_" in l), "no test scenes")
	eq(lines.size(), DirAccess.get_files_at("res://data/scenes").size() - 4 + 2)
	ok(Rect2(0, 0, 640, 400).encloses(_dev().list.box()))
	_pick("한성 마을 (hanseong_town)")
	eq([_game().state.scene, _game().last_change], ["hanseong_town", "res://view/scene.tscn"])
	_f1()
	_pick("장면 고르기")
	_pick("도시 지도")
	eq(_game().last_change, "res://view/world.tscn")
	_f1()
	_pick("장면 고르기")
	_pick("치양 전투")
	eq([_game().last_change, _game().pending_win], ["res://view/battle.tscn", "goguryeo_retreat"])
	v.queue_free()

func test_no_save_written():
	var v := await _scene_view()
	_f1()
	_pick("금 +1000")
	for slot in 3:
		ok(not FileAccess.file_exists("user://test_tmp/save_%d.json" % slot))
	v.queue_free()
