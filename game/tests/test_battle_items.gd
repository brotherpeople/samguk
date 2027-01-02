extends "res://tests/t.gd"

# 전투 중 도구: 규칙(곁이나 자기, 최대를 넘지 않음, 주머니에서 빠짐)과 화면.

const CHIYANG := "res://data/maps/chiyang"
const NONE := "도구가 없습니다!"
const NOBODY := "효과를 볼 장수가 없습니다"

func _game() -> Node:
	return Engine.get_main_loop().root.get_node("Game")

func _json() -> String:
	return FileAccess.get_file_as_string(CHIYANG + ".json")

func _map() -> String:
	return FileAccess.get_file_as_string(CHIYANG + ".txt")

# A battle with the king at (x, y), a friend beside and one two cells off, and room around them.
# [battle, king, beside, far]; [] without use_item.
func _battle() -> Array:
	var s := BattleState.load_battle(_map(), _json(), RulesData.load_default(), 5)
	if not s.has_method("use_item"):
		failures.append("no use_item")
		return []
	s.bag = _game().state.bag
	var king: Unit = s.units[0]
	var others: Array = s.units.slice(3)
	var spot := Vector2i(-1, -1)
	for y in range(1, s.map.size.y - 1):
		for x in range(1, s.map.size.x - 3):
			if spot.x < 0 and range(-1, 4).all(func(dx): return range(-1, 2).all(func(dy):
					var at := s.unit_at(Vector2i(x + dx, y + dy))
					return at == null or at not in others)):
				spot = Vector2i(x, y)
	king.cell = spot
	s.units[1].cell = spot + Vector2i(1, 0)
	s.units[2].cell = spot + Vector2i(2, 0)
	return [s, king, s.units[1], s.units[2]]

func test_herb_gives_only_what_is_missing():
	var b := _battle()
	if b.is_empty():
		return
	var s: BattleState = b[0]
	var king: Unit = b[1]
	var friend: Unit = b[2]
	var bag: Array = _game().state.bag.geunchogo
	bag.assign(["takju", "yakcho"])
	friend.max_troops = 500
	friend.troops = 450
	eq(s.use_item(king, friend, "yakcho"), {"troops": 50, "morale": 0})
	eq(friend.troops, 500)
	eq(bag, ["takju"] as Array[String], "gone from the bag")
	ok(king.acted, "the user has acted")
	ok(not friend.acted, "not the one it was used on")
	var event: Dictionary = s.log.back()
	eq([event.type, event.item, event.amount, event.troops], ["item", "yakcho", 50, 500])

func test_takju_stops_at_the_morale_max():
	var b := _battle()
	if b.is_empty():
		return
	var s: BattleState = b[0]
	var king: Unit = b[1]
	_game().state.bag.geunchogo.assign(["takju"])
	king.morale = 90
	eq(s.use_item(king, king, "takju"), {"troops": 0, "morale": 10}, "on himself")
	eq(king.morale, 100)

func test_takju_gives_twenty():
	var b := _battle()
	if b.is_empty():
		return
	var s: BattleState = b[0]
	_game().state.bag.geunchogo.assign(["takju"])
	b[2].morale = 40
	eq(s.use_item(b[1], b[2], "takju"), {"troops": 0, "morale": 20})
	eq(b[2].morale, 60)

func test_refused_uses_change_nothing():
	var b := _battle()
	if b.is_empty():
		return
	var s: BattleState = b[0]
	var king: Unit = b[1]
	var far: Unit = b[3]
	var enemy: Unit = s.units.filter(func(u): return u.side == 1)[0]
	enemy.cell = king.cell + Vector2i(0, 1)
	var bag: Array = _game().state.bag.geunchogo
	bag.assign(["yakcho"])
	far.troops = 100
	eq(s.use_item(king, far, "yakcho"), {}, "two cells off")
	eq(s.use_item(king, enemy, "yakcho"), {}, "an enemy")
	eq(s.use_item(king, king, "tangyak"), {}, "not carried")
	eq([far.troops, bag, king.acted, s.log], [100, ["yakcho"] as Array[String], false, []])
	s.finish(king)
	eq(s.use_item(king, king, "yakcho"), {}, "has acted")

# A restored battle (no opening talk) on screen, waiting for the player: [view, king, beside, far].
func _view() -> Array:
	var b := _battle()
	if b.is_empty():
		return []
	var s: BattleState = b[0]
	b[2].max_troops = 500
	b[2].troops = 450
	b[3].troops -= 100  # would gain, but is too far
	_game().battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": s.to_dict()}
	await Engine.get_main_loop().physics_frame
	var v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	if not await until(func(): return v.state == v.State.IDLE, 300, "the player's turn"):
		return []
	return [v, v.battle.units[0], v.battle.units[1], v.battle.units[2]]

# The menu of a unit that has just moved, with `option` chosen.
func _choose(v: Node, u: Unit, option: String) -> void:
	v.selected = u
	v._open_menu()
	v.hud._menu.close()
	v.hud._menu.chosen.emit(option)

func test_menu_has_items_before_cancel():
	eq(Hud.menu_options("foot", true), ["공격", "대기", "도구", "취소"] as Array[String])
	eq(Hud.menu_options("foot", false), ["대기", "도구", "취소"] as Array[String])
	eq(Hud.menu_options("scholar", false), ["격려", "대기", "도구", "취소"] as Array[String])

func test_empty_bag_says_so_and_keeps_the_turn():
	var b := await _view()
	if b.is_empty():
		return
	var v: Node = b[0]
	_choose(v, b[1], "도구")
	eq(v.hud._message, NONE)
	if not await until(func(): return v.state == v.State.MOVED and v.hud._message == "", 200, "back to the menu"):
		return
	eq(v.hud._menu._options, ["공격", "대기", "도구", "취소"] if not v._attackable().is_empty() else ["대기", "도구", "취소"])
	ok(not b[1].acted)
	v.queue_free()

func test_use_on_a_neighbour_through_the_menu():
	_game().state.bag.geunchogo.assign(["yakcho"])
	var b := await _view()
	if b.is_empty():
		return
	var v: Node = b[0]
	var king: Unit = b[1]
	var friend: Unit = b[2]
	_choose(v, king, "도구")
	eq(v.items_menu.lines, ["약초 병력+300"] as Array[String], "with what it does")
	eq(v.items_menu.title, "근초고왕의 도구")
	v.items_menu.click_line(0)
	eq(v.state, v.State.ITEM_TARGET)
	eq(v.cursor.targets, [friend.cell] as Array[Vector2i], "who would gain, and is near enough")
	eq(v.cursor.cell, friend.cell)
	v._on_cancel()
	eq(v.items_menu.lines.size(), 1, "one step back: the list")
	v.items_menu.right_click()
	ok("도구" in v.hud._menu._options, "one more: the menu")
	v.hud._menu.close()
	v.hud._menu.chosen.emit("도구")
	v.items_menu.click_line(0)
	v.cursor.jump(friend.cell)
	v._on_accept(friend.cell)
	var seen := {}  # number line -> the troops shown when it appeared
	var bar: Array[int] = []
	var done := await until(func():
			bar.append(v.hud.shown_troops[friend])
			for n in v.map_view.layer.get_children():
				if n is Fx.Number:
					seen[n.line] = v.hud.shown_troops[friend]
			return v.state == v.State.IDLE, 600, "the effect")
	if not done:
		return
	eq(seen, {"+50": 500}, "what it really gave, after the bar")
	ok(bar.any(func(x): return x > 450 and x < 500), "the bar rose in steps")
	eq(friend.troops, 500)
	ok(king.acted)
	eq(_game().state.bag.geunchogo, [] as Array[String])
	_game().state.bag.geungusu.assign(["takju"])
	eq(v.battle.use_item(friend, friend, "takju"), {"troops": 0, "morale": 20})
	# Saving now keeps all of it.
	_game().save(0, {"map": "chiyang", "win": "chiyang_after", "state": v.battle.to_dict()})
	v.free()
	_game().new_game_state_only()
	ok(_game().read_slot(0))
	eq(_game().state.bag.geunchogo, [] as Array[String])
	eq(int(_game().battle_dict.state.units[1].troops), 500)
	eq(int(_game().battle_dict.state.units[1].morale), 90)

func test_notice_names_what_rose():
	var u := Unit.new()
	u.name = "근구수"
	eq(Fx.notice_lines({"type": "item", "target": u, "stat": "troops"}), ["근구수의 병력이 늘었습니다"] as Array[String])
	eq(Fx.notice_lines({"type": "item", "target": u, "stat": "morale"}), ["근구수의 사기가 올랐습니다"] as Array[String])

func test_a_use_that_gives_nothing_is_refused():
	var b := _battle()
	if b.is_empty():
		return
	var s: BattleState = b[0]
	var king: Unit = b[1]
	var bag: Array = _game().state.bag.geunchogo
	bag.assign(["yakcho", "takju"])
	king.morale = 100
	eq(s.use_item(king, king, "yakcho"), {}, "full troops")
	eq(s.use_item(king, king, "takju"), {}, "full morale")
	eq([bag, king.acted, s.log], [["yakcho", "takju"] as Array[String], false, []])

func test_nobody_to_use_it_on_goes_back_to_the_list():
	_game().state.bag.geunchogo.assign(["takju"])
	var b := await _view()
	if b.is_empty():
		return
	var v: Node = b[0]
	for u: Unit in [b[1], b[2]]:
		u.morale = 100
	_choose(v, b[1], "도구")
	var on: bool = _game().settings.sfx
	_game().settings.sfx = true
	v.items_menu.click_line(0)
	_game().settings.sfx = on
	eq(v.hud._message, NOBODY)
	ok(v.fx._players.any(func(p): return p.stream == Fx.SOUNDS.blocked), "the refusal is heard")
	eq(v.state, v.State.NOTICE, "no free cursor")
	if not await until(func(): return not v.items_menu.lines.is_empty(), 200, "back to the list"):
		return
	eq(v.hud._message, "")
	ok(not b[1].acted)
	eq(_game().state.bag.geunchogo, ["takju"] as Array[String])
	v.queue_free()

func test_a_refused_use_does_not_end_the_turn():
	_game().state.bag.geunchogo.assign(["yakcho"])
	var b := await _view()
	if b.is_empty():
		return
	var v: Node = b[0]
	var friend: Unit = b[2]
	_choose(v, b[1], "도구")
	v.items_menu.click_line(0)
	friend.troops = friend.max_troops  # nothing left to give once picked
	v._on_accept(friend.cell)
	if not await until(func(): return v.state == v.State.MOVED, 200, "the menu again"):
		return
	ok(not b[1].acted)
	ok("도구" in v.hud._menu._options)
	eq(_game().state.bag.geunchogo, ["yakcho"] as Array[String])
	v.queue_free()

# A new battle, in which the king then uses his herb on himself.
func _fought() -> Node:
	_game().state.bag.geunchogo.assign(["yakcho", "takju"])
	await Engine.get_main_loop().physics_frame
	var v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	var going: Array[String] = ["geunchogo", "geungusu"]
	v.begin(going)
	Engine.get_main_loop().root.add_child(v)
	var king: Unit = v.battle.units[0]
	king.troops -= 100
	v.battle.use_item(king, king, "yakcho")
	eq(_game().state.bag.geunchogo, ["takju"] as Array[String])
	return v

func test_retry_gives_back_what_was_used():
	var v := await _fought()
	v.battle.result = -1
	v.after_result()
	eq(v.last_action, "restart")
	eq(_game().state.bag.geunchogo, ["yakcho", "takju"] as Array[String])
	v.queue_free()

func test_victory_keeps_it_used():
	var v := await _fought()
	v.battle.result = 1
	v.after_result()
	eq(_game().state.bag.geunchogo, ["takju"] as Array[String])
	v.queue_free()

func test_retry_after_loading_gives_back_too():
	var v := await _fought()
	_game().save(0, {"map": "chiyang", "win": "chiyang_after", "state": v.battle.to_dict()})
	v.free()
	_game().new_game_state_only()
	ok(_game().read_slot(0))
	await Engine.get_main_loop().physics_frame
	v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	eq(_game().state.bag.geunchogo, ["takju"] as Array[String], "as saved")
	v.battle.result = -1
	v.after_result()
	eq(_game().state.bag.geunchogo, ["yakcho", "takju"] as Array[String])
	v.queue_free()

func test_old_mid_battle_save_without_a_start_bag_takes_the_saved_one():
	var v := await _fought()
	var d: Dictionary = v.battle.to_dict()
	d.erase("start_bag")
	_game().save(0, {"map": "chiyang", "win": "chiyang_after", "state": d})
	v.free()
	_game().new_game_state_only()
	ok(_game().read_slot(0))
	await Engine.get_main_loop().physics_frame
	v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	eq(v.battle.start_bag, _game().state.bag)
	var king: Unit = v.battle.units[0]
	king.troops -= 100
	king.acted = false
	v.battle.use_item(king, king, "takju")
	v.battle.result = -1
	v.after_result()
	eq(_game().state.bag.geunchogo, ["takju"] as Array[String])
	v.queue_free()

func test_retry_ignores_a_start_bag_officer_that_is_not_there():
	var v := await _fought()
	v.battle.start_bag["nobody"] = ["yakcho"]
	v.battle.result = -1
	v.after_result()
	eq(v.last_action, "restart")
	eq(_game().state.bag.geunchogo, ["yakcho", "takju"] as Array[String])
	ok(not _game().state.bag.has("nobody"))
	v.queue_free()
