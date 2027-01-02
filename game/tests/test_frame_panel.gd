extends "res://tests/t.gd"

func _frames(n: int) -> void:
	for i in n:
		await Engine.get_main_loop().physics_frame

func _view(path: String) -> Node2D:
	var v: Node2D = load("res://view/%s.tscn" % path).instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	if v is SceneView:
		v.load_scene("hanseong_town")
		for i in 400:  # whatever is said on coming in
			if not v.busy():
				break
			v.dialog.next()
			await _frames(1)
	return v

func test_panel_has_three_boxes_and_four_words():
	eq(FrameUi.BUTTONS, ["장수", "도구", "저장", "시스템"])
	eq(FrameUi.BOXES.size(), 3)
	for box: Rect2 in FrameUi.BOXES:
		ok(FrameUi.PANEL.encloses(box), str(box))
	for i in 4:
		ok(FrameUi.BOXES[2].encloses(FrameUi.button_rect(i)))
		ok(FrameUi.PANEL.encloses(FrameUi.button_rect(i)))
		eq(FrameUi.button_at(FrameUi.button_rect(i).get_center()), FrameUi.BUTTONS[i])
	eq(FrameUi.button_at(Vector2(10, 10)), "")

func test_officers_json_has_the_four():
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/officers.json"))
	eq(d.geunchogo.name, "근초고왕")
	eq(d.geunchogo.int, 78.0)
	eq(d.goheung.cls, "scholar")
	var rows := {"geunchogo": ["cavalry", 82, 92, 78, 600], "geungusu": ["cavalry", 80, 76, 60, 500],
			"makgohae": ["foot", 74, 72, 72, 500], "goheung": ["scholar", 30, 54, 90, 300]}
	for id in rows:
		eq([d[id].cls, int(d[id].might), int(d[id].lead), int(d[id].int), int(d[id].troops)], rows[id], id)
		eq(d[id].face, id)
	ok(not Game.items.has("officer_names"), "moved")

func test_panel_level_is_the_heros():
	Game.state.levels["geunchogo"] = 11
	var v := await _view("scene")
	eq(v._frame._info.level, 11)
	eq(v._frame._info.name, "근초고왕")
	v.queue_free()

func test_a_press_on_a_word_is_emitted():
	var frame := FrameUi.new()
	Engine.get_main_loop().root.add_child(frame)
	var got := []
	frame.button_pressed.connect(func(which): got.append(which))
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = FrameUi.button_rect(2).get_center()
	frame._unhandled_input(event)
	eq(got, ["저장"])
	var motion := InputEventMouseMotion.new()
	motion.position = FrameUi.button_rect(3).get_center()
	frame._unhandled_input(motion)
	eq(frame._hover, "시스템")
	frame.queue_free()

func test_each_button_opens_its_screen():
	for path in ["scene", "world"]:
		var v := await _view(path)
		v._frame.button_pressed.emit("장수")
		ok(v._officers.visible, path)
		ok(v.busy())
		v._officers.right_click()
		ok(not v._officers.visible)
		ok(not v.busy())
		v._frame.button_pressed.emit("저장")
		eq(v._func.list.lines, ["저장", "불러오기"] as Array[String], path)
		v._func.list.right_click()
		ok(not v.busy())
		v._frame.button_pressed.emit("시스템")
		eq(v._func.list.lines, ["속도", "효과음 끄기", "전체 화면", "제목으로"] as Array[String], path)
		v._func.list.right_click()
		ok(not v.busy())
		v._frame.button_pressed.emit("도구")
		ok(v._items.visible, path)
		eq(v._items.list.lines.size(), 11)
		ok(v.busy())
		v._items.list.right_click()
		ok(not v._items.visible)
		ok(not v.busy())
		v.queue_free()

func test_panel_buttons_wait_while_busy():
	var v := await _view("scene")
	v.run_script([{"cmd": "say", "who": "geunchogo", "text": "가나다"}])
	ok(v.busy())
	for which in FrameUi.BUTTONS:
		v._frame.button_pressed.emit(which)
	ok(not v._officers.visible)
	ok(v._func.list.lines.is_empty())
	ok(not v._items.visible)
	v.queue_free()

func test_officer_view_shows_one_officer():
	Game.state.levels["geunchogo"] = 10
	Game.state.exp["geunchogo"] = 30
	Game.state.bag["geunchogo"].append_array(["yakcho", "takju"])
	var view := OfficerView.new()
	Engine.get_main_loop().root.add_child(view)
	eq(view.rows("geunchogo"), ["근초고왕", "기병", "레벨 10", "경험치 30", "무력 82", "통솔 92", "지력 78",
			"병력 640", "장비 환두대도 (공격 +5%)", "약초", "탁주"] as Array[String])
	eq(view.rows("geungusu").slice(9), ["없음"] as Array[String])
	eq(view.rows("geungusu")[7], "병력 500", "at the level he starts with, as in battle")
	var done := []
	var run := func():
		await view.open(Game.state.officers)
		done.append(true)
	run.call()
	eq(view.selected, "geunchogo")
	view.click(view.name_rect(2).get_center())
	eq(view.selected, "makgohae")
	eq(done, [])
	view.click(view.CLOSE.get_center())
	eq(done, [true])
	ok(not view.visible)
	view.queue_free()

# The words are dimmed, and not lit by the mouse, while pressing them does nothing.
func test_words_are_dimmed_while_they_do_nothing():
	Game.state.open_cities = ["hanseong", "chiyang"] as Array[String]
	for path in ["scene", "world"]:
		var v := await _view(path)
		var frame: FrameUi = v._frame
		var motion := InputEventMouseMotion.new()
		motion.position = FrameUi.button_rect(0).get_center()
		v._physics_process(0.0)
		frame._unhandled_input(motion)
		eq(frame.word_color(0), Hud.Y, path + " lit")
		eq(frame.word_color(1), Hud.W, path)
		if v is SceneView:
			v.run_script([{"cmd": "say", "who": "geunchogo", "text": "가나다"}])
		else:
			v.click_city("chiyang" if Game.state.city != "chiyang" else "hanseong")
		ok(v.busy(), path)
		v._physics_process(0.0)
		frame._unhandled_input(motion)
		eq(frame.word_color(0), FrameUi.DIMMED, path + " dimmed, not lit")
		eq(frame.word_color(1), FrameUi.DIMMED, path)
		v.queue_free()
