extends "res://tests/t.gd"

func before_each():
	Game.new_game_state_only()

func _view() -> SceneView:
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.rng_seed = 1
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.load_scene("test_talk")
	return v

func _frames(n: int) -> void:
	for i in n:
		await Engine.get_main_loop().physics_frame

func _skip(v: SceneView) -> void:
	while v.busy():
		v.dialog.next()
		await Engine.get_main_loop().physics_frame

func _click(box: DialogBox, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	box._input(event)

func test_script_says_then_frees():
	var v := _view()
	ok(v.busy(), "talking")
	eq(v.actor("villager").facing, Iso.facing(v.actor("villager").cell, v.player.cell), "speaker turns to listener")
	eq(v.player.facing, Iso.facing(v.player.cell, v.actor("villager").cell), "listener turns to speaker")
	await _skip(v)
	eq(Game.state.open_cities, ["hanseong", "chiyang"] as Array[String])
	ok(not v.dialog.visible)
	v.click_cell(Vector2i(5, 0))
	await v.arrived
	v.queue_free()

func test_talk_repeats_last_line():
	var v := _view()
	await _skip(v)
	var said := []
	for i in 3:
		said.append(v.next_line(v.actor("villager")))
	eq(said, ["첫 말", "둘째 말", "둘째 말"])
	v.queue_free()

func test_still_actor_never_moves():
	var v := _view()
	var at: Vector2i = v.actor("elder").cell
	await _skip(v)
	await _frames(300)
	eq(v.actor("elder").cell, at)
	v.queue_free()

func test_talking_in_free_movement_locks_until_passed():
	var v := _view()
	await _skip(v)
	v.click_cell(v.actor("elder").cell)
	await v.arrived
	ok(v.busy(), "talking")
	ok(v.dialog.visible)
	var at := v.player.cell
	v.click_cell(Vector2i(0, 5))
	v._on_icon("func")
	ok(v._func.list.lines.is_empty(), "no menu while talking")
	await _skip(v)
	eq(v.player.cell, at)
	v.queue_free()

func test_box_types_two_characters_a_frame():
	var box := DialogBox.new()
	Engine.get_main_loop().root.add_child(box)
	var done := []
	var passed := []
	box.advanced.connect(func(): passed.append(true))
	await _frames(1)  # to be at a frame's start: physics_frame comes before the nodes step
	box.say("man", "주민", "가나다라마바사아자차", false).connect(func(): done.append(true))
	eq(box.at.y, 264.0)
	await _frames(2)
	eq(box.shown_text(), "가나다라")
	box.next()
	eq(box.shown_text(), "가나다라마바사아자차", "all at once")
	ok(done.is_empty())
	box.next()
	eq(done.size(), 1)
	eq(passed.size(), 1, "one sound for one line passed")
	ok(not box.visible)
	box.say("man", "주민", "말", true)
	eq(box.at.y, 8.0)
	box.queue_free()

func test_right_button_held_passes_a_page_a_frame():
	var box := DialogBox.new()
	Engine.get_main_loop().root.add_child(box)
	var done := []
	box.say("man", "주민", "한 줄\n".repeat(9), false).connect(func(): done.append(true))  # 3 pages
	await _frames(1)
	_click(box, MOUSE_BUTTON_RIGHT, true)
	await _frames(DialogBox.HOLD_FRAMES)
	ok(not box.fast, "a plain click is not yet a hold")
	eq(done.size(), 0)
	await _frames(6)
	ok(box.fast)
	eq(done.size(), 1)
	_click(box, MOUSE_BUTTON_RIGHT, false)
	ok(not box.fast)
	box.queue_free()

func test_short_right_click_skips_nothing():
	var box := DialogBox.new()
	Engine.get_main_loop().root.add_child(box)
	var passed := []
	box.advanced.connect(func(): passed.append(true))
	box.say("man", "주민", "한 줄\n".repeat(9), false)
	_click(box, MOUSE_BUTTON_RIGHT, true)
	await _frames(6)
	_click(box, MOUSE_BUTTON_RIGHT, false)
	await _frames(DialogBox.HOLD_FRAMES)
	eq(passed.size(), 0)
	ok(box.waiting())
	box.queue_free()

func test_narration_keeps_the_picture_until_cleared():
	var box := DialogBox.new()
	Engine.get_main_loop().root.add_child(box)
	box.narrate("art_chiyang", "고구려군이 치양에 진을 쳤다.")
	eq(box.at.y, 264.0)
	box.next()
	box.next()
	ok(box.visible, "stays up while the scene fades out")
	box.clear()
	ok(not box.visible)
	box.queue_free()

func test_empty_box_is_never_shown():
	var box := DialogBox.new()
	Engine.get_main_loop().root.add_child(box)
	var done := []
	box.say("man", "주민", "", false).connect(func(): done.append(true))
	await _frames(2)
	eq(done.size(), 1)
	ok(not box.visible)
	box.queue_free()

func test_walk_face_and_wait_commands():
	var v := _view()
	await _skip(v)
	v.run_script([{"cmd": "walk", "who": "elder", "to": [4, 5]},
			{"cmd": "face", "who": "elder", "to": "ur"},
			{"cmd": "face", "who": "geunchogo", "to": "elder"},
			{"cmd": "wait", "frames": 5},
			{"cmd": "open", "cities": ["chiyang"]}])
	ok(v.busy())
	await _frames(120)
	ok(not v.busy())
	eq(v.actor("elder").cell, Vector2i(4, 5))
	eq(v.actor("elder").facing, "ur")
	eq(v.player.facing, Iso.facing(v.player.cell, Vector2i(4, 5)))
	eq(Game.state.open_cities, ["chiyang"] as Array[String])
	v.queue_free()

func test_leaving_commands_end_the_script():
	for case in [[{"cmd": "goto", "scene": "test_room"}, "test_room"],
			[{"cmd": "battle", "map": "chiyang", "win": "chiyang_after"}, "battle chiyang"],
			[{"cmd": "title"}, "title"]]:
		var v := _view()
		await _skip(v)
		Game.state.open_cities.clear()
		v.run_script([case[0], {"cmd": "open", "cities": ["chiyang"]}])
		await _frames(40)
		eq(v.last_goto, case[1])
		ok(v.busy(), "leaving")
		ok(Game.state.open_cities.is_empty(), "nothing after it runs")
		v.queue_free()

func test_voice_is_spoken_from_the_bottom():
	var v := _view()
	await _skip(v)
	v.run_script([{"cmd": "say", "who": "sagwan_voice", "to": null, "text": "적어 두리다."}])
	ok(v.dialog.visible)
	eq(v.dialog.at.y, 264.0)
	await _skip(v)
	v.queue_free()

func test_script_waits_for_the_fade_in():
	Game.state.scene = "test_talk"
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	while v.player == null:
		await Engine.get_main_loop().physics_frame
	ok(v.busy())
	ok(not v.dialog.visible, "not while fading in")
	await _frames(40)
	ok(v.dialog.visible)
	v.queue_free()
