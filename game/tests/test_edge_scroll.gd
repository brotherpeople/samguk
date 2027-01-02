extends "res://tests/t.gd"

# On an edge the view can scroll past, a press let go within 12 physics frames is a click on what was
# under it; one held longer only speeds the scroll up, and is not a click.

func _frames(n: int) -> void:
	for i in n:
		await Engine.get_main_loop().physics_frame

# The left button, through the viewport as the mouse's would go.
func _button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = pressed
	Engine.get_main_loop().root.push_input(event, true)

func _click(at: Vector2) -> void:
	_button(at, true)
	_button(at, false)

# A press held for `frames` physics frames, driven by hand, then let go.
func _hold(node: Node, at: Vector2, frames: int) -> void:
	_button(at, true)
	for i in frames:
		node._physics_process(0.0)
	_button(at, false)

func test_cursor_speeds_up_after_a_hold():
	for case in [[true], [false]]:
		var m := MapView.new()
		var c := Cursor.new()
		c.setup(m)
		c.held = func(): return case[0]
		c._mouse = Vector2(m.cell_to_screen(Vector2i(MapView.VIEW.x - 1, 5)))
		for i in 12:
			c._physics_process(0.0)
		eq(m.scroll.x, 1, "not yet faster %s" % case[0])
		for i in 4:
			c._physics_process(0.0)
		eq(m.scroll.x, 2, "after 16 frames, held %s" % case[0])
		for i in 8:
			c._physics_process(0.0)
		eq(m.scroll.x, 4 if case[0] else 3, "after 24 frames, held %s" % case[0])
		c.free()
		m.free()

func _scene() -> SceneView:
	Game.state.flags = ["hanseong_refugees"] as Array[String]
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.rng_seed = 1
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.load_scene("hanseong_town")
	return v

# A screen position 4px inside the window's right edge that a click would walk him to.
func _at_right_edge(v: SceneView) -> Vector2:
	v.scroll = SceneView.clamp_scroll(Vector2i(v.player.position) - SceneView.VIEW / 2, v._bounds())
	v._place_world()
	ok(SceneView.clamp_scroll(v.scroll + Vector2i.RIGHT, v._bounds()) != v.scroll, "it can still scroll")
	for y in range(16, int(FrameUi.WINDOW.size.y) - 16, 8):
		var at := FrameUi.WINDOW.position + Vector2(FrameUi.WINDOW.size.x - 4, y)
		var c := v.cell_at(at)
		if c != v.player.cell and v.grid.walkable(c) and v.other_at(c) == null and v.door_at(c).is_empty():
			return at
	ok(false, "no walkable cell on the edge")
	return Vector2.ZERO

func test_scene_edge_tap_walks():
	var v := _scene()
	await _frames(1)
	var at := _at_right_edge(v)
	var to := v.cell_at(at)
	_hold(v, at, 12)
	eq(v._goal, to)
	v.queue_free()

func test_scene_edge_hold_is_not_a_walk():
	var v := _scene()
	await _frames(1)
	var at := _at_right_edge(v)
	_hold(v, at, 13)
	eq(v._goal, SceneView.NOWHERE)
	ok(not v.player.walking())
	v.queue_free()

func test_scene_edge_press_while_walking_is_a_click_at_once():
	var v := _scene()
	await _frames(1)
	var at := _at_right_edge(v)
	var to := v.cell_at(at)
	var first := v.player.cell
	for d in SceneGrid.DIRS:
		if v.grid.walkable(v.player.cell + d) and v.other_at(v.player.cell + d) == null and v.player.cell + d != to:
			first = v.player.cell + d
	v.click_cell(first)
	ok(v.player.walking(), "walking")
	_button(at, true)
	eq(v._goal, to)
	_button(at, false)
	v.queue_free()

# 16px every 8 frames; every 4 once the button has been held for more than 12.
func test_scene_held_push_scrolls_twice_as_often():
	var v := _scene()
	await _frames(1)
	var at := _at_right_edge(v)
	v.mouse = func(): return at
	for case in [[true, [16, 16]], [false, [16, 0]]]:
		v.held = func(): return case[0]
		v._held_frames = 20 if case[0] else 0
		v._push_wait = 0
		var moved := []
		for n in 2:
			var from := v.scroll.x
			for i in 4:
				v._held_frames = v._held_frames + 1 if case[0] else 0
				v._push()
			moved.append(v.scroll.x - from)
		eq(moved, case[1], "held %s" % case[0])
		v.scroll.x -= moved[0] + moved[1]
	v.queue_free()

func test_world_edge_tap_is_a_click_and_a_hold_is_not():
	Game.state.city = "hanseong"
	Game.state.open_cities = ["hanseong", "chiyang"] as Array[String]
	var v: WorldView = load("res://view/world.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	await _frames(1)
	# A reachable city 4px inside an edge the view can still scroll past.
	var size := Vector2i(FrameUi.WINDOW.size)
	var found := false
	for id: String in ["hanseong", "chiyang"]:
		var castle := Vector2i(v.map.cities[id].pos[0], v.map.cities[id].pos[1] - 4)
		for at: Vector2i in [Vector2i(4, castle.y - v.scroll.y), Vector2i(size.x - 4, castle.y - v.scroll.y),
				Vector2i(castle.x - v.scroll.x, 4), Vector2i(castle.x - v.scroll.x, size.y - 4)]:
			var to := castle - at
			var on_screen := FrameUi.WINDOW.position + Vector2(at)
			var way := SceneView.push_dir(on_screen)
			if not found and way != Vector2i.ZERO and v._clamp(to) == to and v._clamp(to + way) != to:
				v.scroll = to
				v._place_map()
				eq(v.city_at(on_screen), id)
				_hold(v, on_screen, 13)
				ok(not v.busy(), "a hold: no walk and no entering")
				v.scroll = to
				v._place_map()
				_hold(v, on_screen, 12)
				ok(v.busy(), "a tap: a click on the city")
				found = true
	ok(found, "an edge to try")
	v.queue_free()

func _battle_view() -> Node:
	await _frames(1)
	var s := BattleState.load_battle(FileAccess.get_file_as_string("res://data/maps/chiyang.txt"),
			FileAccess.get_file_as_string("res://data/maps/chiyang.json"), RulesData.load_default(), 5)
	Game.battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": s.to_dict()}
	var v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	await until(func(): return v.state == v.State.IDLE, 600, "the player's turn")
	return v

func test_battle_edge_tap_selects_and_a_hold_does_not():
	var v := await _battle_view()
	var u: Unit = v.battle.units.filter(func(x: Unit): return x.side == 0 and not x.hidden)[0]
	# His cell as the window's leftmost, with more map to the left.
	u.cell.x = maxi(u.cell.x, 1)
	v.map_view._scroll_to(Vector2i(u.cell.x, u.cell.y - MapView.VIEW.y / 2))
	var at := Vector2(v.map_view.cell_to_screen(u.cell))
	eq(v.map_view.edge_direction(at).x, -1)
	_hold(v.cursor, at, 13)
	eq([v.state, v.selected], [v.State.IDLE, null])
	v.map_view._scroll_to(Vector2i(u.cell.x, u.cell.y - MapView.VIEW.y / 2))
	_hold(v.cursor, at, 12)
	eq(v.selected, u)
	v.queue_free()

# At the map's own border nothing can scroll, and a unit there must still take a click.
func test_battle_press_at_the_map_border_is_a_click():
	var v := await _battle_view()
	var u: Unit = v.battle.units.filter(func(x: Unit): return x.side == 0 and not x.hidden)[0]
	u.cell = Vector2i(0, 5)
	v.map_view._scroll_to(Vector2i.ZERO)
	_click(Vector2(v.map_view.cell_to_screen(u.cell)))
	eq(v.selected, u)
	v.queue_free()
