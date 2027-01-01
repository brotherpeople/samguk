extends "res://tests/t.gd"

func before_each():
	Game.new_game_state_only()
	Game.state.city = "hanseong"
	Game.state.open_cities = ["hanseong", "chiyang"] as Array[String]

func _view() -> WorldView:
	var v: WorldView = load("res://view/world.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	return v

func _frames(n: int) -> void:
	for i in n:
		await Engine.get_main_loop().physics_frame

# Where a city's castle is on the screen.
func _screen(v: WorldView, id: String) -> Vector2:
	return FrameUi.WINDOW.position + Vector2(v.map.cities[id].pos[0], v.map.cities[id].pos[1]) \
			- Vector2(v.scroll) - Vector2(0, 4)

func test_closed_city_does_nothing_and_open_city_walks():
	var g = Engine.get_main_loop().root.get_node("Game")
	g.new_game_state_only()
	g.state.city = "hanseong"; g.state.open_cities = ["hanseong", "chiyang"] as Array[String]
	var v = load("res://view/world.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.click_city("pyeongyang")
	await Engine.get_main_loop().physics_frame
	eq(g.state.city, "hanseong")
	v.click_city("chiyang")
	await v.arrived
	eq(g.state.city, "chiyang")
	v.queue_free()

func test_walk_locks_input_and_ends_in_the_city_scene():
	var v := _view()
	v.click_city("chiyang")
	ok(v.busy(), "walking")
	v._on_button("시스템")
	ok(v._func.list.lines.is_empty(), "no menu while walking")
	v.click_city("hanseong")
	await v.arrived
	eq(Game.state.city, "chiyang")
	eq(v.last_goto, "chiyang_camp")
	eq(v.hero_at, Vector2i(144, 150))
	ok(v.busy(), "leaving")
	v.queue_free()

func test_current_city_enters_at_once():
	var v := _view()
	v.click_city("hanseong")
	await v.arrived
	eq(v.last_goto, "hanseong_town")
	eq(v.hero_at, Vector2i(311, 244), "no walk")
	v.queue_free()

func test_closed_city_sounds_blocked_and_menu_locks():
	var v := _view()
	var sfx: bool = Game.settings.sfx
	Game.settings.sfx = true
	v.click_city("pyeongyang")
	Game.settings.sfx = sfx
	eq(v._fx._players[0].stream, Fx.SOUNDS.blocked)
	ok(not v.busy())
	v._on_button("시스템")
	v.click_city("chiyang")
	await _frames(3)
	eq(v.hero_at, Vector2i(311, 244), "busy")
	v._func.list.right_click()
	ok(not v.busy())
	v.queue_free()

func test_reachable_needs_an_open_city_and_a_road():
	Game.state.open_cities.append("pyeongyang")
	var v := _view()
	eq(["hanseong", "chiyang", "pyeongyang", "sugok"].map(v.reachable), [true, true, false, false])
	v.queue_free()

func test_cities_are_found_under_the_mouse():
	var v := _view()
	eq(v.city_at(_screen(v, "hanseong")), "hanseong")
	eq(v.city_at(_screen(v, "chiyang")), "chiyang")
	eq(v.city_at(_screen(v, "chiyang") + Vector2(-60, 60)), "")
	eq(v.city_at(Vector2(500, 100)), "", "the panel")
	v.queue_free()

func test_only_enemy_land_is_darkened_and_view_starts_on_the_hero():
	var v := _view()
	var shaded := v._map.get_children().filter(func(n): return n is Polygon2D)
	eq(shaded.size(), 1)
	eq(shaded[0].uv, shaded[0].polygon)
	eq(v.scroll, Vector2i(87, 68))  # hanseong (311, 244) centred: x 311 - 224, y 244 - 176
	v.queue_free()

func test_as_the_current_scene_it_fades_in_locked():
	var v := _view()
	Engine.get_main_loop().current_scene = v
	await _frames(2)
	ok(v.busy(), "fading in")
	await _frames(40)
	ok(not v.busy())
	eq(v._fx.level, 0)
	v.queue_free()

func test_back_in_hanseong_he_stands_at_the_gate():
	var v := _view()
	v.no_scene_change = false  # Game records instead
	v.click_city("hanseong")
	await v.arrived
	eq(Game.state.scene, "hanseong_town")
	var at := Game.state.player_cell
	eq(at, Vector2i(13, 2))
	var town := SceneView.read_scene("hanseong_town")
	ok(SceneView.grid_for(town).walkable(at), "a cell he can stand on")
	ok(town.exits.any(func(e): return SceneView._cell(e.cell) == at + Vector2i.UP), "before the gate")
	ok(town.actors.all(func(a): return SceneView._cell(a.cell) != at), "and nobody is there")
	v.queue_free()

func test_a_city_that_is_not_on_the_map_falls_back_to_hanseong():
	Game.state.city = "atlantis"
	var v := _view()
	eq(Game.state.city, "hanseong")
	eq(v.hero_at, Vector2i(311, 244))
	v.queue_free()

func test_opens_map_of_city():
	var v := _view()
	eq(v.map_id, "han")
	eq(v._art.resource_path, "res://assets/story/world_han.png")
	v.queue_free()
	Game.state.city = "geumseong"
	v = _view()
	eq(v.map_id, "southeast")
	eq(v._art.resource_path, "res://assets/story/world_southeast.png")
	eq(v.hero_at, Vector2i(436, 205))
	eq(v.city_at(_screen(v, "geumseong")), "geumseong")
	eq(v._map.get_children().filter(func(n): return n is Polygon2D).size(), 0, "no enemy there")
	v.queue_free()

func test_flags_fly_for_every_land_but_our_own():
	for id in WorldMap.MAPS:
		var m := WorldMap.load(FileAccess.get_file_as_string("res://data/world/%s.json" % id))
		for t: Dictionary in m.territories:
			eq(WorldView.NATIONS.has(t.nation), t.kind != "own", "%s %s" % [id, t.nation])

func test_city_hover():
	var v := _view()
	var at := {"mouse": _screen(v, "chiyang")}
	v.mouse = func() -> Vector2: return at.mouse
	await _frames(2)
	eq(Cursors.kind, "hand")
	eq(v._name_color("chiyang"), Hud.Y)
	eq(v._name_color("hanseong"), Hud.W)
	ok(v._ring.visible, "outlined")
	eq(v._ring.position, Vector2(144, 150) - WorldView.CASTLE_AT - Vector2.ONE)
	ok(v._tag.visible)
	eq(v._tag.text, "치양")
	await _frames(ActorSprite.BLINK_FRAMES)
	ok(not v._ring.visible, "plain")
	await _frames(ActorSprite.BLINK_FRAMES)
	ok(v._ring.visible, "outlined again")
	at.mouse += Vector2(0, 80)  # empty land
	await _frames(2)
	eq(Cursors.kind, "arrow")
	ok(not v._ring.visible)
	ok(not v._tag.visible)
	eq(v._name_color("chiyang"), Hud.W)
	Game.state.open_cities = ["hanseong"] as Array[String]
	at.mouse = _screen(v, "chiyang")
	await _frames(2)
	eq(Cursors.kind, "arrow", "a closed city")
	ok(not v._ring.visible)
	ok(not v._tag.visible)
	eq(v._name_color("chiyang"), WorldView.NAME_DIM)
	v.queue_free()

func test_no_hover_behind_the_menu_and_the_arrow_is_left_behind():
	var v := _view()
	var at := _screen(v, "chiyang")
	v.mouse = func() -> Vector2: return at
	await _frames(2)
	v._on_button("시스템")
	await _frames(2)
	eq(Cursors.kind, "arrow")
	ok(not v._ring.visible)
	v._func.list.right_click()
	await _frames(2)
	eq(Cursors.kind, "hand")
	v.queue_free()
	await _frames(2)
	eq(Cursors.kind, "arrow")

func test_a_save_in_a_city_of_either_map_loads():
	for city in ["sugok", "geumseong"]:
		Game.state.city = city
		var back := GameState.from_dict(JSON.parse_string(JSON.stringify(Game.state.to_dict())))
		ok(back != null and back.city == city, city)
	Game.state.city = "atlantis"
	eq(GameState.from_dict(Game.state.to_dict()), null)
