extends "res://tests/t.gd"

# 전투 중 도구: 규칙(곁이나 자기, 최대를 넘지 않음, 주머니에서 빠짐)과 화면.

const CHIYANG := "res://data/maps/chiyang"
const NONE := "도구가 없습니다!"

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
	eq(v.items_menu.lines, [_game().items.consumables.yakcho.name] as Array[String])
	eq(v.items_menu.title, "근초고왕의 도구")
	v.items_menu.click_line(0)
	eq(v.state, v.State.ITEM_TARGET)
	eq(v.cursor.targets, [king.cell, friend.cell] as Array[Vector2i], "not the one two cells off")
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
	# Saving now keeps both.
	_game().save(0, {"map": "chiyang", "win": "chiyang_after", "state": v.battle.to_dict()})
	v.free()
	_game().new_game_state_only()
	ok(_game().read_slot(0))
	eq(_game().state.bag.geunchogo, [] as Array[String])
	eq(int(_game().battle_dict.state.units[1].troops), 500)

func test_notice_names_what_rose():
	var u := Unit.new()
	u.name = "근구수"
	eq(Fx.notice_lines({"type": "item", "target": u, "stat": "troops"}), ["근구수의 병력이 늘었습니다"] as Array[String])
	eq(Fx.notice_lines({"type": "item", "target": u, "stat": "morale"}), ["근구수의 사기가 올랐습니다"] as Array[String])
