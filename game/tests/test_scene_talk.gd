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
	await _up(v)
	ok(v.dialog.visible)
	var at := v.player.cell
	v.click_cell(Vector2i(0, 5))
	v._on_button("시스템")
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
	box.say("man", "주민", "가나다라마바사아자차", TalkSlots.BOTTOM).connect(func(): done.append(true))
	eq(box.at.y, 252.0)
	await _frames(2)
	eq(box.shown_text(), "가나다라")
	box.next()
	eq(box.shown_text(), "가나다라마바사아자차", "all at once")
	ok(done.is_empty())
	box.next()
	eq(done.size(), 1)
	eq(passed.size(), 1, "one sound for one line passed")
	ok(not box.visible)
	box.say("man", "주민", "말", TalkSlots.TOP)
	eq(box.at.y, 8.0)
	box.queue_free()

func test_right_button_held_passes_a_page_a_frame():
	var box := DialogBox.new()
	Engine.get_main_loop().root.add_child(box)
	var done := []
	box.say("man", "주민", "한 줄\n".repeat(9), TalkSlots.BOTTOM).connect(func(): done.append(true))  # 3 pages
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
	box.say("man", "주민", "한 줄\n".repeat(9), TalkSlots.BOTTOM)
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
	eq(box.at.y, 252.0)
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
	box.say("man", "주민", "", TalkSlots.BOTTOM).connect(func(): done.append(true))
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
		if case[0].cmd == "battle":
			v._func.ask.answer(false)  # no save before it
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
	eq(v.dialog.at.y, 252.0)
	await _skip(v)
	v.queue_free()

func test_script_waits_for_the_fade_in():
	Game.state.scene = "test_talk"
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	await until(func(): return v.player != null, 600, "the scene to load")
	ok(v.busy())
	ok(not v.dialog.visible, "not while fading in")
	await _frames(40)
	ok(v.dialog.visible)
	v.queue_free()

func _say(who: String, text: String) -> Dictionary:
	return {"cmd": "say", "who": who, "to": null, "text": text}

# A figure hops before its words.
func _up(v: SceneView) -> void:
	await until(func(): return v.dialog.waiting(), 600, "the words")

func _pass(v: SceneView) -> void:
	v.dialog.next()  # the rest of the page
	v.dialog.next()  # past it

func test_two_speakers_use_both_boxes():
	var v := _view()
	await _skip(v)
	v.run_script([_say("villager", "첫 말"), _say("elder", "둘째 말"),
			{"cmd": "wait", "frames": 3}, _say("villager", "셋째 말")])
	await _up(v)
	var first := 0 if v.dialog.at.y == 8.0 else 1
	var second := 1 - first
	ok(not v.dialog.box(second).visible, "one box for one speaker")
	_pass(v)
	await _up(v)
	ok(v.dialog.box(first).visible and v.dialog.box(second).visible, "both up")
	near(v.dialog.box(first).modulate.r, 0.7)
	eq(v.dialog.box(first).words, "첫 말", "the last page stays")
	eq(v.dialog.box(second).modulate, Color.WHITE)
	_pass(v)
	ok(v.dialog.box(first).visible and v.dialog.box(second).visible, "up while the script waits")
	await _up(v)
	await _frames(5)
	eq(v.dialog.box(first).words, "셋째 말", "the first speaker's box again")
	eq(v.dialog.box(first).modulate, Color.WHITE)
	near(v.dialog.box(second).modulate.r, 0.7)
	await _skip(v)
	ok(not v.dialog.visible, "gone when the script ends")
	ok(not v.dialog.box(first).visible and not v.dialog.box(second).visible)
	v.queue_free()

func test_narration_closes_the_other_box():
	var v := _view()
	await _skip(v)
	v.run_script([_say("villager", "첫 말"), _say("elder", "둘째 말"), {"cmd": "narrate", "text": "서술"}])
	await _up(v)
	_pass(v)
	await _up(v)
	_pass(v)
	eq(v.dialog.at.y, 252.0)
	ok(not v.dialog.box(TalkSlots.TOP).visible)
	ok(v.dialog.box(TalkSlots.BOTTOM).visible)
	await _skip(v)
	v.queue_free()

func test_leaving_closes_the_boxes():
	var v := _view()
	await _skip(v)
	v.run_script([_say("villager", "첫 말"), _say("elder", "둘째 말"), {"cmd": "goto", "scene": "test_room"}])
	await _up(v)
	_pass(v)
	await _up(v)
	_pass(v)
	ok(not v.dialog.visible, "not left up through the fade out")
	await _frames(40)
	v.queue_free()

func test_box_key_picks_the_slot():
	var v := _view()
	await _skip(v)
	var say := _say("villager", "말")
	for case in [["top", 8.0], ["bottom", 252.0]]:
		say["box"] = case[0]
		v.run_script([say])
		await _up(v)
		eq(v.dialog.at.y, case[1])
		await _skip(v)
	v.queue_free()

func test_each_talk_picks_by_position():
	var v := _view()
	await _skip(v)
	for who in ["villager", "elder", "villager"]:
		v.talk(v.actor(who))
		await _up(v)
		var y := int(v.actor(who).position.y) - v.scroll.y
		eq(v.dialog.at.y, 8.0 if DialogLayout.box_on_top(y, 352) else 252.0, who)
		await _skip(v)
	v.queue_free()

func test_page_end_marker():
	var box := DialogBox.new()
	Engine.get_main_loop().root.add_child(box)
	ok(not box.finished_page(), "nothing up")
	box.say("man", "주민", "한 줄\n".repeat(4), TalkSlots.BOTTOM)  # 2 pages
	ok(not box.finished_page(), "typing")
	ok(not box.last_page())
	box.next()
	ok(box.finished_page())
	box.next()
	ok(not box.finished_page())
	ok(box.last_page())
	box.next()
	ok(box.finished_page())
	box.next()
	ok(not box.finished_page(), "passed")
	box.queue_free()

func test_speaker_hops_then_talks():
	var v := _view()
	await _skip(v)
	var elder := v.actor("elder")
	var feet := elder.position
	v.run_script([_say("elder", "말")])
	var heights: Array[int] = []
	while not v.dialog.waiting() and heights.size() < 40:
		heights.append(elder.hop_y)
		await Engine.get_main_loop().physics_frame
	eq(heights, [0, -1, -1, -2, -2, -1, -1, 0, 0, -1, -1, -2, -2, -1, -1, 0] as Array[int], "two hops of 8 frames")
	eq(elder.hop_y, 0)
	eq(elder.position, feet, "the figure itself stays put")
	await _frames(2)
	eq(v.dialog.shown_text(), "말")
	await _skip(v)
	v.queue_free()

func test_fast_forward_does_not_hop():
	var v := _view()
	await _skip(v)
	v.dialog.fast = true
	v.run_script([_say("elder", "말")])
	eq(v.actor("elder").hop_y, 0)
	await _frames(3)
	ok(not v.busy())
	v.queue_free()

func _speakers(v: SceneView) -> Array:
	return v.actors().filter(func(a): return a.speaking).map(func(a): return a.id)

func test_marker_only_on_speaker():
	var v := _view()
	await _skip(v)
	v.run_script([_say("villager", "첫 말"), _say("elder", "둘째 말"), _say("sagwan_voice", "셋째 말")])
	eq(_speakers(v), ["villager"], "from the start of the hop")
	await _up(v)
	_pass(v)
	await _up(v)
	eq(_speakers(v), ["elder"])
	_pass(v)
	eq(_speakers(v), [], "a voice has no figure")
	await _skip(v)
	v.queue_free()

func test_marker_goes_with_the_box():
	var v := _view()
	await _skip(v)
	for script in [[_say("elder", "말")], [_say("elder", "말"), {"cmd": "narrate", "text": "서술"}]]:
		v.run_script(script)
		await _up(v)
		eq(_speakers(v), ["elder"])
		_pass(v)
		eq(_speakers(v), [])
		await _skip(v)
	v.talk(v.actor("elder"))
	await _up(v)
	eq(_speakers(v), ["elder"])
	await _skip(v)
	eq(_speakers(v), [], "after a talk in passing")
	v.queue_free()

func test_tail_points_at_the_figure():
	var v := _view()
	await _skip(v)
	v.run_script([_say("elder", "말")])
	await _up(v)
	var slot := TalkSlots.TOP if v.dialog.at.y == 8.0 else TalkSlots.BOTTOM
	eq(v.dialog.box(slot).tail_x, int(v.actor("elder").position.x) - v.scroll.x)
	await _skip(v)
	v.queue_free()

func test_no_tail_without_figure():
	var v := _view()
	await _skip(v)
	v.run_script([_say("sagwan_voice", "말")])
	eq(v.dialog.box(TalkSlots.BOTTOM).tail_x, -1, "a voice")
	await _skip(v)
	var elder := v.actor("elder")
	ok(v._tail_x(elder) >= 0)
	v.scroll.x = int(elder.position.x) + 1  # left of the window
	eq(v._tail_x(elder), -1, "off screen")
	eq(v._tail_x(null), -1)
	v.queue_free()

func test_narration_is_centred():
	eq(DialogBox.NARRATION_AT.x * 2 + DialogLayout.NARRATION_WIDTH, DialogBox.SIZE.x)
	var box := DialogBox.new()
	Engine.get_main_loop().root.add_child(box)
	box.narrate("", "가".repeat(25))  # 400 wide
	box.next()
	eq(box.shown_text(), "가".repeat(24) + "\n가")
	box.say("man", "주민", "가".repeat(22), TalkSlots.BOTTOM)
	box.next()
	eq(box.shown_text(), "가".repeat(21) + "\n가", "speech keeps its own width")
	box.queue_free()

func test_same_speaker_does_not_hop_again():
	var v := _view()
	await _skip(v)
	v.run_script([_say("elder", "첫 말"), _say("elder", "둘째 말"), _say("villager", "셋째 말")])
	await _up(v)
	_pass(v)
	ok(v.dialog.waiting(), "no hop before the second line")
	eq(v.actor("elder").hop_y, 0)
	_pass(v)
	ok(not v.dialog.waiting(), "another speaker hops")
	await _skip(v)
	v.talk(v.actor("elder"))
	ok(not v.dialog.waiting(), "a new talk hops")
	await _skip(v)
	v.queue_free()

# The window of the first of two speakers, both windows up.
func _first_of_two(v: SceneView, between: Array) -> DialogBox.Box:
	v.run_script([_say("elder", "첫 말")] + between + [_say("villager", "둘째 말")])
	await _up(v)
	var slot := TalkSlots.TOP if v.dialog.at.y == 8.0 else TalkSlots.BOTTOM
	_pass(v)
	await _up(v)
	return v.dialog.box(slot)

func test_tail_follows_a_walk():
	var v := _view()
	await _skip(v)
	var elder := v.actor("elder")
	var from := int(elder.position.x) - v.scroll.x
	var window: DialogBox.Box = await _first_of_two(v, [])
	await elder.walk(v.grid.path(elder.cell, Vector2i(4, 5)))  # a resident passing by, say
	await _frames(2)
	ok(window.visible)
	ok(window.tail_x != from, "not at the empty spot")
	eq(window.tail_x, int(elder.position.x) - v.scroll.x)
	await _skip(v)
	v.queue_free()

func test_tail_goes_while_the_figure_is_off_screen():
	var v := _view()
	await _skip(v)
	var window: DialogBox.Box = await _first_of_two(v, [])
	var elder := v.actor("elder")
	var other := v.dialog.box(TalkSlots.TOP if window == v.dialog.box(TalkSlots.BOTTOM) else TalkSlots.BOTTOM)
	await _frames(2)
	ok(window.tail_x >= 0 and other.tail_x >= 0, "both windows have tails")
	var before := v.scroll
	var side := signf(elder.position.x - v.actor("villager").position.x)
	ok(side != 0)
	# The elder just past one side, the villager still in the window.
	v.scroll.x = int(elder.position.x) - (SceneView.VIEW.x + 1 if side > 0 else -1)
	await _frames(2)
	eq(window.tail_x, -1)
	ok(other.tail_x >= 0)
	v.scroll = before
	await _frames(2)
	eq(window.tail_x, int(elder.position.x) - v.scroll.x, "back in sight")
	await _skip(v)
	v.queue_free()

func _typed(v: SceneView) -> void:
	await until(func(): return v.dialog.finished_page(), 600, "the page to be typed")

func _enter_once() -> SceneView:
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.load_scene("test_once")
	return v

func test_once_script_runs_once():
	var v := _enter_once()
	await _typed(v)
	eq(v.dialog.box(TalkSlots.TOP if v.dialog.at.y == 8.0 else TalkSlots.BOTTOM).words, "처음 한 번.")
	ok(Game.state.flags.is_empty(), "not before it ends")
	ok(Game.state.open_cities.is_empty(), "the script waits for it")
	await _skip(v)
	eq(Game.state.flags, ["test_refugees"] as Array[String])
	eq(Game.state.open_cities, ["chiyang"] as Array[String], "then the usual script")
	v.queue_free()
	Game.state.open_cities.clear()
	var again := _enter_once()
	ok(not again.busy() and not again.dialog.visible, "only the first time")
	eq(Game.state.open_cities, ["chiyang"] as Array[String])
	eq(Game.state.flags, ["test_refugees"] as Array[String])
	again.queue_free()

func test_once_script_survives_save():
	var v := _enter_once()
	await _skip(v)
	v.queue_free()
	ok(Game.save(0, {}))
	Game.new_game_state_only()
	ok(Game.read_slot(0))
	var again := _enter_once()
	ok(not again.busy() and not again.dialog.visible)
	again.queue_free()

func test_once_script_runs_after_the_fade_in():
	Game.state.scene = "test_once"
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	await _frames(40)
	ok(v.dialog.waiting(), "talking after the fade")
	await _skip(v)
	eq(Game.state.flags, ["test_refugees"] as Array[String])
	v.queue_free()

func test_picture_then_say_bottom():
	var v := _view()
	await _skip(v)
	var top := v.dialog.box(TalkSlots.TOP)
	var bottom := v.dialog.box(TalkSlots.BOTTOM)
	var scroll := v.scroll
	v.run_script([{"cmd": "picture", "image": "cut_3"}, _say("villager", "첫 말"),
			{"cmd": "wait", "frames": 3}, _say("elder", "둘째 말"), {"cmd": "narrate", "text": "서술"},
			_say("villager", "셋째 말"), {"cmd": "unpicture"}, _say("villager", "넷째 말"),
			_say("elder", "다섯째 말")])
	for words in ["첫 말", "둘째 말", "서술", "셋째 말"]:
		ok(v.dialog.waiting(), "no hop behind a picture: " + words)
		ok(v.dialog.has_picture(), "picture stays: " + words)
		await _typed(v)
		eq(bottom.words, words)
		ok(bottom.visible and not top.visible, "bottom only: " + words)
		eq(bottom.tail_x, -1, "no tail into the picture")
		await _frames(2)
		eq(bottom.tail_x, -1)
		v.dialog.next()
		while v.busy() and not v.dialog.waiting():
			ok(v.dialog.has_picture() or words == "셋째 말", "up between lines")
			await Engine.get_main_loop().physics_frame
	await _up(v)
	ok(not v.dialog.has_picture(), "unpicture")
	eq(v.scroll, scroll)
	var first := 0 if v.dialog.at.y == 8.0 else 1
	_pass(v)
	await _up(v)
	ok(v.dialog.box(first).visible and v.dialog.box(1 - first).visible, "two boxes again")
	ok(v.dialog.box(1 - first).tail_x >= 0)
	await _skip(v)
	v.queue_free()

func test_picture_goes_when_the_script_ends():
	var v := _view()
	await _skip(v)
	v.run_script([{"cmd": "picture", "image": "cut_1"}, {"cmd": "free"}])
	ok(not v.busy() and not v.dialog.has_picture() and not v.dialog.visible)
	v.queue_free()

func test_speech_under_a_picture_keeps_its_own_width():
	var box := DialogBox.new()
	Engine.get_main_loop().root.add_child(box)
	box.show_picture("cut_1")
	box.say("man", "주민", "가".repeat(22), TalkSlots.BOTTOM)
	box.next()
	eq(box.shown_text(), "가".repeat(21) + "\n가")
	ok(not box.box(TalkSlots.BOTTOM).plain, "beside the face")
	box.queue_free()

func test_speech_clears_a_narration_on_black():
	var box := DialogBox.new()
	Engine.get_main_loop().root.add_child(box)
	box.narrate("", "서술")
	ok(box.box(TalkSlots.BOTTOM).plain)
	box.say("man", "주민", "말", TalkSlots.TOP)
	ok(not box.narrating())
	box.queue_free()

# Words on black are gone as soon as the next command is speech, not only once the speaker hopped.
func test_black_clears_before_the_speaker_hops():
	var v := _view()
	await _skip(v)
	v.run_script([{"cmd": "narrate", "text": "가"}, {"cmd": "say", "who": "villager", "text": "나"}])
	await _frames(2)
	v.dialog.next()
	v.dialog.next()
	await _frames(2)
	ok(not v.dialog.waiting(), "still hopping")
	ok(not v.dialog.narrating(), "with the scene in view")
	await _skip(v)
	v.queue_free()

func test_narration_over_the_scene():
	var v := _view()
	await _skip(v)
	v.run_script([{"cmd": "narrate", "over": true, "text": "가"}, {"cmd": "say", "who": "villager", "text": "나", "box": "top"}])
	await _frames(2)
	ok(v.dialog.waiting() and not v.dialog.narrating(), "no black behind it")
	ok(v.dialog.box(TalkSlots.BOTTOM).plain and v.dialog.box(TalkSlots.BOTTOM).visible)
	v.dialog.next()
	v.dialog.next()
	await _frames(20)
	ok(v.dialog.box(TalkSlots.TOP).visible)
	ok(not v.dialog.box(TalkSlots.BOTTOM).visible, "the narration does not linger under the talk")
	await _skip(v)
	v.queue_free()

func test_voice_speaks_with_its_face():
	var v := _view()
	await _skip(v)
	v.run_script([{"cmd": "say", "who": "myeongrimu", "face": "myeongrimu", "name": "명림우", "text": "가"}])
	await _frames(2)
	var box := v.dialog.box(TalkSlots.BOTTOM)
	eq([box.face, box.speaker, box.tail_x], ["myeongrimu", "명림우", -1])
	await _skip(v)
	v.queue_free()

func test_left_click_cuts_the_hop_short():
	var v := _view()
	await _skip(v)
	v.run_script([{"cmd": "say", "who": "villager", "text": "가"}])
	await _frames(3)
	var who := v.actor("villager")
	ok(who.hop_y != 0 and not v.dialog.waiting(), "hopping, no words yet")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(4, 380)  # below the scene window counts too
	v._unhandled_input(click)
	eq(who.hop_y, 0)
	ok(v.dialog.waiting(), "the words are up at once")
	eq(v.dialog.shown_text(), "", "and the click did not pass them")
	await _skip(v)
	v.queue_free()

func test_windows_close_before_figures_move():
	for command in [{"cmd": "walk", "who": "villager", "to": [1, 4]}, {"cmd": "hide", "who": "villager"},
			{"cmd": "show", "who": "villager"}]:
		var v := _view()
		await _skip(v)
		v.run_script([{"cmd": "say", "who": "villager", "text": "가"}, command, {"cmd": "wait", "frames": 30}])
		await until(func(): return v.dialog.waiting(), 600, "the words")
		v.dialog.next()
		v.dialog.next()
		await _frames(2)
		ok(v.busy(), "still in the script")
		ok(not v.dialog.visible, command.cmd)
		ok(not v.actor("villager").speaking, "unmarked")
		await _skip(v)
		v.queue_free()

func test_say_while_another_walks():
	Game.settings.speed = 0  # 3 slow cells (24 frames) outlast the speaker's hop (16)
	var v := _view()
	await _skip(v)
	v.run_script([{"cmd": "walk", "who": "elder", "to": [4, 4], "wait": false},
			{"cmd": "say", "who": "villager", "text": "걷는 동안 말한다."}])
	await until(func(): return v.dialog.waiting(), 600, "the words")
	ok(v.actor("elder").walking(), "말이 먼저 시작된다")
	var slot := TalkSlots.TOP if v.dialog.at.y == 8.0 else TalkSlots.BOTTOM
	eq(v.dialog.box(slot).tail_x, v._tail_x(v.actor("villager")))
	ok(v.actor("villager").speaking)
	ok(not v.actor("elder").speaking)
	await until(func(): return not v.actor("elder").walking(), 600, "the elder to arrive")
	eq(v.actor("elder").cell, Vector2i(4, 4))
	await _skip(v)
	v.queue_free()

func test_dialog_window_moves_the_boxes():
	var box := DialogBox.new()
	eq([box.box(TalkSlots.TOP).position.y, box.box(TalkSlots.BOTTOM).position.y], [8.0, 252.0])
	box.window = Rect2(8, 40, 448, 352)
	eq([box.box(TalkSlots.TOP).position.y, box.box(TalkSlots.BOTTOM).position.y], [40.0, 284.0])
	eq(box.at, Vector2(8, 284))
	box.free()
