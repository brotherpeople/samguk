extends "res://tests/t.gd"

func before_each():
	Game.new_game_state_only()

func _shop() -> ShopView:
	var s := ShopView.new()
	Engine.get_main_loop().root.add_child(s)
	s.run("hanseong", "merchant")
	s.skip_talk()
	return s

func _click(box: DialogBox, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	box._input(event)

func test_buy_flow_and_back_to_list():
	var g = Engine.get_main_loop().root.get_node("Game")
	g.new_game_state_only()
	var s := ShopView.new()
	Engine.get_main_loop().root.add_child(s)
	s.run("hanseong", "merchant")
	s.skip_talk()
	s.pick_item(1)   # 탕약
	s.confirm_count()
	s.pick_officer(2)  # 막고해
	s.ask.answer(true)
	eq(g.state.gold, 350)
	eq(g.state.bag["makgohae"], ["tangyak"] as Array[String])
	s.skip_talk()
	ok(s.item_list_open(), "back to the item list")
	s.close(); ok(not s.item_list_open())
	s.queue_free()

func test_lines_of_the_lists():
	var s := _shop()
	eq(s.list.lines, ["약초 병력+300 50G", "탕약 병력+800 150G", "탁주 사기+20 80G"] as Array[String])
	ok(s.list.box().end.x <= FrameUi.WINDOW.end.x, "the gold in the panel stays in sight")
	s.pick_item(0)
	s.confirm_count()
	eq(s.list.lines, ["근초고왕 소모품 0/4", "근구수 소모품 0/4", "막고해 소모품 0/4",
			"고흥 소모품 0/4", "아지 소모품 0/4", "목라근자 소모품 0/4", "거칠 소모품 0/4", "해루 소모품 0/4",
			"사오 소모품 0/4", "국지 소모품 0/4"] as Array[String])
	ok(s.list.box().end.y <= 400, "ten officers fit")
	ok(not s.item_list_open(), "the officers are up")
	s.queue_free()

func test_closing_the_officers_returns_to_the_items():
	var s := _shop()
	s.pick_item(0)
	s.confirm_count()
	s.close()  # back to the count
	s.close()
	ok(s.item_list_open())
	eq(Game.state.gold, 500)
	s.queue_free()

func test_refusals_change_nothing():
	for case in [[10, 0, "돈이 모자랍니다"], [500, 4, "더 가질 수 없습니다"]]:
		Game.new_game_state_only()
		Game.state.gold = case[0]
		for i in case[1]:
			Game.state.bag["geunchogo"].append("yakcho")
		var s := _shop()
		var done := []
		s.bought.connect(func(): done.append("bought"))
		s.pick_item(0)
		if case[1] > 0:  # refused at the officer, not at the goods
			s.confirm_count()
			s.pick_officer(0)
		ok(s.dialog.waiting(), "the merchant declines")
		eq(s.dialog._pages[0], case[2])
		eq(s._fx._players.filter(func(p): return p.stream == Fx.SOUNDS.blocked).size(), 1)
		eq(Game.state.gold, case[0])
		eq(Game.state.bag["geunchogo"].size(), case[1])
		ok(done.is_empty())
		s.skip_talk()
		if case[1] > 0:  # still at the officers
			eq(s.list.lines.size(), 10)
		else:
			ok(s.item_list_open())
		s.queue_free()

func test_closing_ends_the_run():
	var s := _shop()
	var done := []
	s.closed.connect(func(): done.append(true))
	s.close()
	eq(s.dialog._pages[0], "감사합니다. 또 오십시오")
	s.skip_talk()
	eq(done.size(), 1)
	s.queue_free()

# The list takes the release, so a button held through the words must not stay noted.
func test_held_right_button_does_not_skip_the_next_words():
	var s := ShopView.new()
	Engine.get_main_loop().root.add_child(s)
	s.run("hanseong", "merchant")
	_click(s.dialog, true)
	await _frames(5)  # not yet a hold when the list comes up
	s.skip_talk()
	await _frames(DialogBox.HOLD_FRAMES + 2)
	ok(not s.dialog.fast)
	s.queue_free()

func test_sounds_can_be_turned_off():
	var fx := Fx.new()
	Engine.get_main_loop().root.add_child(fx)
	fx.setup_screen()
	var was := Game.settings.sfx
	Game.settings.sfx = false
	fx.sound("coin")
	ok(fx._players.all(func(p): return p.stream == null))
	Game.settings.sfx = true
	fx.sound("coin")
	ok(fx._players.any(func(p): return p.stream == Fx.SOUNDS.coin))
	Game.settings.sfx = was
	fx.queue_free()

func test_merchant_opens_the_shop_and_holds_the_scene():
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.load_scene("test_talk")
	while v.busy():
		v.dialog.next()
		await Engine.get_main_loop().physics_frame
	v.actor("elder").data.shop = "hanseong"
	v.click_cell(v.actor("elder").cell)
	await v.arrived
	await until(func(): return v.dialog.waiting(), 600, "the shopkeeper's words")  # it hops first
	v.shop.skip_talk()  # its own line, then the greeting
	ok(v.shop.item_list_open())
	ok(v.busy(), "the shop holds the scene")
	v.shop.pick_item(0)
	v.shop.confirm_count()
	v.shop.pick_officer(0)
	v.shop.ask.answer(true)
	eq(v._frame._info.gold, 450)
	v.shop.skip_talk()  # the thanks
	v.shop.close()
	v.shop.skip_talk()  # the farewell
	ok(not v.busy())
	v.queue_free()

func _press(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = at
		event.pressed = pressed
		Engine.get_main_loop().root.push_input(event, true)

func _line(s: ShopView, i: int) -> Vector2:
	return s.list.box().position + Vector2(ListMenu.FRAME + 4, ListMenu.FRAME + i * ListMenu.LINE + 4)

func _frames(n: int) -> void:
	for i in n:
		await Engine.get_main_loop().physics_frame

func test_question_stays_while_the_officers_are_up():
	var s := _shop()
	s.pick_item(0)
	s.confirm_count()
	await _frames(20)
	ok(s.dialog.visible, "the question is up")
	eq(s.dialog.shown_text(), "어느 분께 드릴까요?")
	ok(not s.list.lines.is_empty(), "and so are the officers")
	s.pick_officer(0)
	ok(not s.dialog.visible, "gone with the officers")
	s.ask.answer(true)
	s.skip_talk()
	ok(s.item_list_open())
	s.pick_item(0)
	s.confirm_count()
	s.close()
	s.close()
	eq(s.dialog.box(TalkSlots.BOTTOM).words, "감사합니다. 또 필요한 것이 있습니까?", "the last words are back")
	s.queue_free()

# Through the viewport: the list gets the mouse before the box that is up.
func test_real_clicks_reach_the_officers_under_the_question():
	var s := _shop()
	_press(_line(s, 0))
	_press(CountBox.YES.get_center())
	ok(s.dialog.visible)
	_press(_line(s, 2))
	_press(AskBox.YES.get_center())
	eq(Game.state.bag["makgohae"], ["yakcho"] as Array[String])
	s.skip_talk()
	_press(_line(s, 0))
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_RIGHT
	down.position = _line(s, 0)
	down.pressed = true
	Engine.get_main_loop().root.push_input(down, true)  # and held
	ok(s.item_list_open(), "right click goes back")
	await _frames(DialogBox.HOLD_FRAMES + 2)
	eq(s.dialog._held, -1, "the list took the button")
	ok(not s.dialog.fast)
	s.queue_free()

func test_a_shop_without_goods_does_not_hold_the_scene():
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.load_scene("test_talk")
	while v.busy():
		v.dialog.next()
		await Engine.get_main_loop().physics_frame
	v.actor("elder").data.shop = "nowhere"
	v.click_cell(v.actor("elder").cell)
	await v.arrived
	await until(func(): return v.dialog.waiting(), 600, "the shopkeeper's words")  # it hops first
	v.shop.skip_talk()  # its own line
	await _frames(3)
	ok(not v.busy())
	ok(v.shop.list.lines.is_empty())
	v.queue_free()

# The same in the scene, where the box belongs to the scene and not to the shop.
func test_real_clicks_in_a_scene():
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.load_scene("test_talk")
	while v.busy():
		v.dialog.next()
		await Engine.get_main_loop().physics_frame
	v.actor("elder").data.shop = "hanseong"
	v.talk(v.actor("elder"))
	await until(func(): return v.dialog.waiting(), 600, "the shopkeeper's words")  # it hops first
	v.shop.skip_talk()
	_press(_line(v.shop, 0))
	_press(CountBox.YES.get_center())
	ok(v.dialog.visible, "the question is up")
	_press(_line(v.shop, 1))
	_press(AskBox.YES.get_center())
	eq(Game.state.bag["geungusu"], ["yakcho"] as Array[String])
	v.shop.skip_talk()
	v.shop.close()
	v.shop.skip_talk()
	ok(not v.busy())
	v.queue_free()
