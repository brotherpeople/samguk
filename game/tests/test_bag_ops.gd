extends "res://tests/t.gd"

func test_give_moves_one_item():
	var s := GameState.new_game(Game.items)
	s.bag.geunchogo.assign(["yakcho", "takju"]); s.bag.geungusu.assign([])
	eq(BagOps.give(s, "geunchogo", 1, "geungusu"), "")
	eq(s.bag.geunchogo, ["yakcho"] as Array[String]); eq(s.bag.geungusu, ["takju"] as Array[String])

func test_give_to_full_bag_moves_nothing():
	var s := GameState.new_game(Game.items)
	s.bag.geunchogo.assign(["yakcho"]); s.bag.geungusu.assign(["yakcho", "yakcho", "yakcho", "yakcho"])
	eq(BagOps.give(s, "geunchogo", 0, "geungusu"), "full")
	eq(s.bag.geunchogo.size(), 1); eq(s.bag.geungusu.size(), 4)

func test_give_to_oneself_moves_nothing():
	var s := GameState.new_game(Game.items)
	s.bag.geunchogo.assign(["yakcho", "takju"])
	eq(BagOps.give(s, "geunchogo", 0, "geunchogo"), "same")
	eq(s.bag.geunchogo, ["yakcho", "takju"] as Array[String])

func test_drop_removes_one():
	var s := GameState.new_game(Game.items)
	s.bag.goheung.assign(["yakcho", "tangyak"])
	BagOps.drop(s, "goheung", 0)
	eq(s.bag.goheung, ["tangyak"] as Array[String])

# After a frame: this file can run first, before the root takes input.
func _view() -> ItemsView:
	await Engine.get_main_loop().physics_frame
	var v := ItemsView.new()
	Engine.get_main_loop().root.add_child(v)
	return v

# Through the viewport, as a player's mouse.
func _press(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = at
		event.pressed = pressed
		Engine.get_main_loop().root.push_input(event, true)

func _line(v: ItemsView, i: int) -> void:
	var below := (v.list.lines.size() - i) * ListMenu.LINE  # from the window's bottom: a title is above
	_press(Vector2(v.list.box().position.x + ListMenu.FRAME + 4, v.list.box().end.y - ListMenu.FRAME - below + 4))

func _back() -> void:
	_press(Vector2(300, 300), MOUSE_BUTTON_RIGHT)

const OFFICERS: Array[String] = ["근초고왕 1/4", "근구수 0/4", "막고해 0/4", "고흥 0/4", "아지 0/4",
		"목라근자 0/4", "거칠 0/4", "해루 0/4", "사오 0/4", "국지 0/4", "닫기"]

func test_items_view_gives_by_mouse():
	Game.state.bag["geunchogo"].append("yakcho")
	var v := await _view()
	var done := []
	var run := func():
		await v.open(Game.state)
		done.append(true)
	run.call()
	eq(v.list.lines, OFFICERS)
	_line(v, 0)
	eq(v.list.lines, ["약초"] as Array[String])
	_line(v, 0)
	eq(v.list.lines, ["건네기", "버리기"] as Array[String])
	_line(v, 0)
	eq(v.list.lines, Array(OFFICERS.slice(1, -1), TYPE_STRING, "", null))
	_line(v, 0)
	eq(Game.state.bag["geungusu"], ["yakcho"] as Array[String])
	eq(Game.state.bag["geunchogo"], [] as Array[String])
	eq(v.list.lines[1], "근구수 1/4", "nothing left to show: the officers again")
	eq(done, [])
	_back()
	eq(done, [true])
	ok(not v.visible)
	v.queue_free()

func test_items_view_empty_and_full():
	Game.state.bag["geunchogo"].append("yakcho")
	Game.state.bag["geungusu"].append_array(["takju", "takju", "takju", "takju"])
	var v := await _view()
	v.open(Game.state)
	_line(v, 2)  # 막고해 carries nothing
	eq(v.message, "도구가 없습니다")
	ok(v.list.lines.is_empty())
	_press(Vector2(300, 300))
	eq(v.message, "")
	eq(v.list.lines.size(), 11)
	_line(v, 0); _line(v, 0); _line(v, 0); _line(v, 0)  # to 근구수, whose bag is full
	eq(v.message, "더 가질 수 없습니다")
	_back()
	eq(v.list.lines[0], "근구수 4/4", "back to who is to take it")
	eq(Game.state.bag["geunchogo"], ["yakcho"] as Array[String])
	eq(Game.state.bag["geungusu"].size(), 4)
	v.queue_free()

func test_items_view_drops_after_asking():
	Game.state.bag["geunchogo"].append_array(["tangyak", "yakcho"])
	var v := await _view()
	v.open(Game.state)
	_line(v, 0); _line(v, 0); _line(v, 1)
	eq(v.question, "'탕약'을 버립니다. 괜찮습니까?")
	_press(v.NO.get_center())
	eq(v.question, "")
	eq(v.list.lines, ["건네기", "버리기"] as Array[String], "아니오 goes one step back")
	_line(v, 1)
	_back()
	eq(v.list.lines, ["건네기", "버리기"] as Array[String], "so does the right button")
	eq(Game.state.bag["geunchogo"].size(), 2)
	_line(v, 1)
	_press(v.YES.get_center())
	eq(Game.state.bag["geunchogo"], ["yakcho"] as Array[String])
	eq(v.list.lines, ["약초"] as Array[String], "the rest of his things")
	_line(v, 0); _line(v, 1)
	eq(v.question, "'약초'를 버립니다. 괜찮습니까?")
	v.queue_free()

func test_items_view_goes_back_a_step_at_a_time():
	Game.state.bag["geunchogo"].append("yakcho")
	var v := await _view()
	v.open(Game.state)
	_line(v, 0); _line(v, 0); _line(v, 0)
	_back()
	eq(v.list.lines, ["건네기", "버리기"] as Array[String])
	_back()
	eq(v.list.lines, ["약초"] as Array[String])
	_back()
	eq(v.list.lines, OFFICERS)
	_back()
	ok(v.list.lines.is_empty() and not v.visible)
	v.queue_free()

func test_items_view_names_each_step_and_closes_by_a_line():
	Game.state.bag["geunchogo"].append("yakcho")
	var v := await _view()
	var done := []
	var run := func():
		await v.open(Game.state)
		done.append(true)
	run.call()
	eq(v.list.title, "누구의 도구")
	_line(v, 0)
	eq(v.list.title, "근초고왕 · 무슨 도구")
	_line(v, 0); _line(v, 0)
	eq(v.list.title, "약초 · 누구의 주머니")
	_back(); _back(); _back()
	eq(v.list.title, "누구의 도구")
	eq(v.list.line_at(v.list.box().position + Vector2(12, 12)), -1, "the title is not a line")
	_line(v, 10)  # 닫기
	eq(done, [true])
	ok(not v.visible)
	v.queue_free()
