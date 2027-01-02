extends "res://tests/t.gd"

# 영걸전식 상인 대화: 물건 → 개수 → 받을 장수 → 확인.

const ASK_COUNT := "'약초'를 선택하셨습니다. 몇 개 필요하십니까?"
const WHO := "어느 분께 드릴까요?"
const THANKS := "감사합니다. 또 필요한 것이 있습니까?"
const BYE := "감사합니다. 또 오십시오"

var s: ShopView

# Past the greeting, at the goods; false (failing) for a shop without the new steps.
func _shop() -> bool:
	s = ShopView.new()
	Engine.get_main_loop().root.add_child(s)
	s.run("hanseong", "merchant")
	if not s.has_method("count_up"):
		ok(false, "no count box")
		return false
	eq(_said(), "저는 상인입니다만…")
	s.skip_talk()
	ok(s.item_list_open(), "the goods")
	return true

func _said() -> String:
	return s.dialog._pages[0].replace("\n", " ") if s.dialog.waiting() else ""

func _blocked() -> int:
	return s._fx._players.filter(func(p): return p.stream == Fx.SOUNDS.blocked).size()

func test_buying_several():
	if not _shop():
		return
	var done := []
	s.bought.connect(func(): done.append(true))
	s.pick_item(0)
	eq(_said(), ASK_COUNT)
	ok(s.counter.is_open(), "the count box")
	eq(s.counter.label(), "1개 합계 50G")
	s.count_up()
	s.count_up()
	eq(s.counter.label(), "3개 합계 150G")
	s.confirm_count()
	ok(not s.counter.is_open())
	eq(_said(), WHO)
	eq(s.list.lines.size(), 10)
	s.pick_officer(1)
	eq(s.ask.question, "'근구수' 님께 드립니다. 맞습니까?")
	eq(Game.state.gold, 500, "not before 예")
	s.ask.answer(true)
	eq(Game.state.gold, 350)
	eq(Game.state.bag["geungusu"], ["yakcho", "yakcho", "yakcho"] as Array[String])
	eq(done.size(), 1)
	eq(_said(), THANKS)
	s.skip_talk()
	ok(s.item_list_open(), "the goods again")
	s.queue_free()

func test_the_name_takes_its_particle():
	if not _shop():
		return
	s.pick_item(1)
	eq(_said(), "'탕약'을 선택하셨습니다. 몇 개 필요하십니까?")
	s.queue_free()

func test_count_stays_between_one_and_what_can_be_had():
	# [gold, free slots of the roomiest bag, most]
	for case in [[500, 4, 4], [160, 4, 3], [500, 2, 2]]:
		Game.new_game_state_only()
		Game.state.gold = case[0]
		for officer in Game.state.officers:
			for i in GameState.BAG_SIZE - case[1]:
				Game.state.bag[officer].append("yakcho")
		if not _shop():
			return
		s.pick_item(0)
		s.count_down()
		eq(s.counter.label(), "1개 합계 50G")
		for i in 9:
			s.count_up()
		eq(s.counter.label(), "%d개 합계 %dG" % [case[2], case[2] * 50])
		s.count_down()
		eq(s.counter.label(), "%d개 합계 %dG" % [case[2] - 1, (case[2] - 1) * 50])
		s.queue_free()

func test_no_keeps_everything_and_asks_who_again():
	if not _shop():
		return
	s.pick_item(0)
	s.confirm_count()
	s.pick_officer(0)
	s.ask.answer(false)
	eq(s.ask.question, "")
	eq(_said(), WHO)
	eq(s.list.lines.size(), 10)
	eq(Game.state.gold, 500)
	eq(Game.state.bag["geunchogo"].size(), 0)
	s.queue_free()

func test_right_button_goes_one_step_back():
	if not _shop():
		return
	var done := []
	s.closed.connect(func(): done.append(true))
	s.pick_item(0)
	s.count_up()
	s.confirm_count()
	s.pick_officer(0)
	s.close()  # the question: back to the officers
	eq(s.ask.question, "")
	eq(_said(), WHO)
	s.close()  # back to the count, as it was
	eq(_said(), ASK_COUNT)
	eq(s.counter.label(), "2개 합계 100G")
	s.close()  # back to the goods
	ok(not s.counter.is_open())
	ok(s.item_list_open())
	ok(not s.dialog.visible, "the question went")
	s.close()
	eq(_said(), BYE)
	eq(done.size(), 0, "not before the words are passed")
	s.skip_talk()
	eq(done.size(), 1)
	eq(Game.state.gold, 500)
	s.queue_free()

func test_not_enough_gold_stays_at_the_goods():
	Game.state.gold = 40
	if not _shop():
		return
	s.pick_item(0)
	eq(_said(), "돈이 모자랍니다")
	eq(_blocked(), 1)
	ok(not s.counter.is_open())
	s.skip_talk()
	ok(s.item_list_open())
	s.queue_free()

func test_every_bag_full_stays_at_the_goods():
	for officer in Game.state.officers:
		for i in GameState.BAG_SIZE:
			Game.state.bag[officer].append("yakcho")
	if not _shop():
		return
	s.pick_item(0)
	eq(_said(), "더 가질 수 없습니다")
	s.skip_talk()
	ok(s.item_list_open())
	s.queue_free()

func test_a_bag_too_small_stays_at_the_officers():
	for i in 3:
		Game.state.bag["geunchogo"].append("yakcho")
	if not _shop():
		return
	s.pick_item(0)
	s.count_up()
	s.confirm_count()
	s.pick_officer(0)
	eq(_said(), "더 가질 수 없습니다")
	eq(_blocked(), 1)
	eq(s.ask.question, "")
	s.dialog.next()  # the rest of the words,
	s.dialog.next()  # and past them (skip_talk would pass the next question too)
	eq(_said(), WHO)
	eq(s.list.lines.size(), 10)
	eq(Game.state.gold, 500)
	eq(Game.state.bag["geunchogo"].size(), 3)
	s.queue_free()

func test_rules_buy_all_or_nothing():
	var st := Game.state
	if not Shop.new().has_method("max_count"):
		ok(false, "no max_count")
		return
	st.bag["geunchogo"].append("yakcho")
	eq(Shop.max_count(st, Game.items, "yakcho", "geunchogo"), 3)
	eq(Shop.max_count(st, Game.items, "yakcho", ""), 4, "the roomiest bag")
	eq(Shop.max_count(st, Game.items, "tangyak", ""), 3, "the gold")
	eq(Shop.buy(st, Game.items, "yakcho", "geunchogo", 4), "full")
	eq(Shop.buy(st, Game.items, "tangyak", "geungusu", 4), "no_gold")
	eq(st.gold, 500)
	eq(st.bag["geunchogo"].size(), 1)
	eq(st.bag["geungusu"].size(), 0)
	eq(Shop.buy(st, Game.items, "yakcho", "geunchogo", 3), "ok")
	eq(st.gold, 350)
	eq(st.bag["geunchogo"].size(), 4)

# Through the viewport: the count box and the question get the mouse before the words behind.
func test_real_clicks_through_the_steps():
	if not _shop():
		return
	_press(_line(0))
	_press(CountBox.UP.get_center())
	_press(CountBox.UP.get_center())
	_press(CountBox.DOWN.get_center())
	eq(s.counter.label(), "2개 합계 100G")
	_press(Vector2(20, 20))  # outside: nothing
	ok(s.counter.is_open())
	_press(CountBox.YES.get_center())
	_press(_line(2))
	_press(AskBox.NO.get_center())
	_press(_line(2))
	_press(AskBox.YES.get_center())
	eq(Game.state.bag["makgohae"], ["yakcho", "yakcho"] as Array[String])
	eq(_said(), THANKS)
	s.skip_talk()
	_press(_line(0))
	_press(Vector2(20, 20), MOUSE_BUTTON_RIGHT)
	ok(s.item_list_open(), "right click leaves the count box")
	s.queue_free()

func test_the_count_box_clears_the_talk_box():
	if not ResourceLoader.exists("res://view/count_box.gd"):
		ok(false, "no count box")
		return
	ok(CountBox.BOX.end.y <= DialogBox.BOTTOM_Y, "%s" % CountBox.BOX)
	for button: Rect2 in [CountBox.UP, CountBox.DOWN, CountBox.YES]:
		ok(CountBox.BOX.encloses(button))

func _press(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = at
		event.pressed = pressed
		Engine.get_main_loop().root.push_input(event, true)

func _line(i: int) -> Vector2:
	return s.list.box().position + Vector2(ListMenu.FRAME + 4, ListMenu.FRAME + i * ListMenu.LINE + 4)
