extends "res://tests/t.gd"

func before_each():
	Game.new_game_state_only()
	Game.state.flags = ["hanseong_refugees"] as Array[String]  # the town has had its one-time script

func _view() -> SceneView:
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.rng_seed = 1
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.load_scene("test_room")
	return v

func _frames(n: int) -> void:
	for i in n:
		await Engine.get_main_loop().physics_frame

func test_walk_reaches_cell_and_never_overlaps():
	var v := _view()
	v.click_cell(Vector2i(5, 0))
	await v.arrived
	eq(v.player.cell, Vector2i(5, 0))
	for a in v.actors():
		ok(a == v.player or a.cell != v.player.cell)
	v.queue_free()

func test_click_while_walking_finishes_step_then_turns():
	var v := _view()
	v.click_cell(Vector2i(5, 0))
	await _frames(2)  # physics_frame comes before the nodes step, so one frame moves nothing
	eq(v.player.cell, Vector2i(1, 0))
	ok(v.player.position != Vector2(Iso.to_px(v.player.cell)), "mid-step")
	v.click_cell(Vector2i(0, 5))
	await v.arrived
	eq(v.player.cell, Vector2i(0, 5))
	eq(v.player.position, Vector2(Iso.to_px(Vector2i(0, 5))), "ends on a cell centre")
	eq(Game.state.player_cell, Vector2i(0, 5), "kept for saving")
	v.queue_free()

func test_blocked_cell_and_busy_ignore_clicks():
	var v := _view()
	var start := v.player.cell
	v.click_cell(Vector2i(2, 2))  # the jar
	await _frames(2)
	eq(v.player.cell, start, "blocked")
	v._on_icon("func")
	ok(v.busy())
	v.click_cell(Vector2i(5, 0))
	await _frames(2)
	eq(v.player.cell, start, "busy")
	v._func.list.right_click()
	v.click_cell(Vector2i(5, 0))
	await _frames(2)
	ok(v.player.cell != start, "the same click moves once free, within as many frames")
	v.queue_free()

func test_clicked_resident_turns_at_once():
	var v := _view()
	var who := v.actor("villager")
	eq(who.facing, "dl")
	v.click_cell(who.cell)
	eq(who.facing, Iso.facing(who.cell, v.player.cell))
	v.queue_free()

func test_fade_in_is_busy():
	Game.state.scene = "test_room"
	Game.state.player_cell = Vector2i(4, 5)  # beside the door
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)  # loads and fades in by itself
	await until(func(): return v.player != null, 600, "the scene to load")
	ok(v.busy(), "fading in")
	v.click_cell(Vector2i(5, 5))
	await _frames(2)
	eq(v.player.cell, Vector2i(4, 5))
	await _frames(40)
	ok(not v.busy())
	eq(v._fx.level, 0)
	v.click_cell(Vector2i(5, 5))
	await v.arrived
	ok(v.busy(), "fading out")
	await _frames(40)
	eq(v.last_goto, "test_room")
	v.queue_free()

func test_door_leaves_once_and_locks():
	var v := _view()
	v.click_cell(Vector2i(5, 5))
	await v.arrived
	ok(v.busy(), "leaving")
	v.click_cell(Vector2i(0, 0))
	v._on_icon("func")
	ok(v._func.list.lines.is_empty(), "no menu while leaving")
	await _frames(40)
	eq(v.last_goto, "test_room")
	eq(v.player.cell, Vector2i(5, 5), "the click while leaving was ignored")
	eq(v.player.position, Vector2(Iso.to_px(Vector2i(5, 5))))
	v.queue_free()

func test_menu_on_the_last_step_to_a_door_does_not_enter():
	var v := _view()
	v.click_cell(Vector2i(5, 5))
	await until(func(): return v.player.cell == Vector2i(5, 5), 600, "the last step")
	v._on_icon("func")
	v._func.list.right_click()
	await _frames(20)
	ok(not v.busy())
	eq(v.last_goto, "")
	v.queue_free()

func test_menu_locks_the_scene_until_closed():
	var v := _view()
	v.click_cell(Vector2i(5, 0))
	await _frames(2)
	v._on_icon("func")
	ok(v.busy())
	var lines: Array[String] = v._func.list.lines.duplicate()
	v._on_icon("officers")
	eq(v._func.list.lines, lines, "not opened twice")
	ok(v._officers.lines.is_empty())
	var at := v.player.cell
	v.click_cell(Vector2i(0, 5))
	await _frames(20)
	eq(v.player.cell, at, "stopped after its step")
	eq(v.player.position, Vector2(Iso.to_px(at)))
	eq(Game.state.player_cell, at)
	v._func.list.right_click()
	ok(not v.busy())
	v.queue_free()

func test_officer_list():
	Game.state.bag["geunchogo"].append_array(["yakcho", "takju"])
	var v := _view()
	v._on_icon("officers")
	ok(v.busy())
	eq(v._officers.lines.size(), 4)
	eq(v._officers.lines[0], "근초고왕  환두대도  약초, 탁주")
	v._officers.right_click()
	ok(not v.busy())
	v.queue_free()

func test_talk_walks_beside_and_both_turn():
	var v := _view()
	var who := v.actor("villager")
	v.click_cell(who.cell)
	await v.arrived
	eq((v.player.cell - who.cell).length_squared(), 1, "beside")
	eq(v.player.facing, Iso.facing(v.player.cell, who.cell))
	eq(who.facing, Iso.facing(who.cell, v.player.cell))
	v.queue_free()

func test_resident_wanders_in_zone():
	var v := _view()
	var who := v.actor("villager")
	var seen := {}
	for i in 600:
		await Engine.get_main_loop().physics_frame
		seen[who.cell] = true
		ok(Rect2i(1, 3, 4, 2).has_point(who.cell), str(who.cell))
		ok(who.cell != v.player.cell)
	ok(seen.size() > 1, "moved")
	v.queue_free()

func test_saved_cell_is_restored():
	Game.state.player_cell = Vector2i(4, 1)
	var v := _view()
	eq(v.player.cell, Vector2i(4, 1))
	v.queue_free()

func test_saved_cell_under_a_resident_moves_the_resident():
	Game.state.player_cell = Vector2i(3, 3)
	var v := _view()
	eq(v.player.cell, Vector2i(3, 3))
	ok(v.actor("villager").cell != Vector2i(3, 3))
	v.queue_free()

func test_unknown_scene_falls_back():
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.load_scene("no_such_scene")
	if SceneView.read_scene(SceneView.FALLBACK).is_empty():
		eq(v.last_goto, "title")
	else:
		eq(Game.state.scene, SceneView.FALLBACK)
	v.queue_free()

func test_grass_and_field_are_not_walkable():
	var g := SceneView.grid_for({"size": [4, 1], "floor": ["dgfw"],
			"floor_keys": {"d": "dirt", "g": "grass", "f": "field", "w": "wood"}})
	eq([g.walkable(Vector2i(0, 0)), g.walkable(Vector2i(1, 0)), g.walkable(Vector2i(2, 0)),
			g.walkable(Vector2i(3, 0))], [true, false, false, true])

func test_tent_is_walkable_indoor():
	var g := SceneView.grid_for({"size": [2, 1], "floor": ["tg"],
			"floor_keys": {"t": "tent", "g": "grass"}})
	eq([g.walkable(Vector2i(0, 0)), g.walkable(Vector2i(1, 0))], [true, false])
	ok("tent" in SceneView.INDOOR)

func test_view_scrolls_inside_the_scene():
	var bounds := Rect2i(-384, -72, 832, 480)
	eq(SceneView.clamp_scroll(Vector2i(-999, 999), bounds), Vector2i(-384, 56))
	eq(SceneView.clamp_scroll(Vector2i(50, 0), Rect2i(-96, -72, 192, 160)), Vector2i(-224, -168), "centred")
	var step := Vector2i(4, 2)
	eq(SceneView.follow_step(Vector2i.ZERO, Vector2i(200, 150), step), Vector2i.ZERO, "in the middle")
	eq(SceneView.follow_step(Vector2i.ZERO, Vector2i(400, 50), step), Vector2i(4, -2))
	eq(SceneView.follow_step(Vector2i.ZERO, Vector2i(338, 150), step), Vector2i(2, 0), "not past")
	eq(SceneView.push_dir(Vector2(12, 180)), Vector2i(-1, 0))
	eq(SceneView.push_dir(Vector2(455, 359)), Vector2i(1, 1))
	eq(SceneView.push_dir(Vector2(470, 180)), Vector2i.ZERO, "the panel")

func test_marker_bobs_two_pixels_once_a_second():
	eq(ActorSprite.MARKER_BOB.size(), 60)
	eq(ActorSprite.MARKER_BOB.min(), -2); eq(ActorSprite.MARKER_BOB.max(), 0)
	eq(ActorSprite.marker_lift(0), ActorSprite.marker_lift(60))

func test_marker_bob_runs_while_speaking():
	var a := ActorSprite.new()
	a.setup("man", Vector2i(1, 1), "dr")
	a.speaking = true
	var lifts := []
	for i in 60:
		lifts.append(ActorSprite.marker_lift(a._bob))
		a._physics_process(0.0)
	eq(lifts, Array(ActorSprite.MARKER_BOB))
	a.speaking = true  # the next line is theirs too: the bob goes on
	eq(a._bob, 60)
	a.speaking = false
	a.speaking = true
	eq(a._bob, 0, "a new speaker starts low")
	a.free()

func test_one_cell_walk_shows_the_step_frame():
	for speed in 3:
		Game.settings.speed = speed
		var a := ActorSprite.new()
		a.setup("man", Vector2i(1, 1), "dr")
		a.walk([Vector2i(2, 1)] as Array[Vector2i])
		a.step_frame()
		eq(a.frame(), 1, "stepping at speed %d" % speed)
		while a.walking():
			a.step_frame()
		eq(a.frame(), 0, "standing")
		a.free()

# A real left click on an opaque pixel of a prop piece, `from` its top left.
func _click_art(v: SceneView, rect: Rect2, anchor: Vector2i, cell: Vector2i) -> void:
	var image := SceneView.PROPS.get_image()
	var top_left := Vector2(Iso.to_px(cell) - anchor)
	var middle := Vector2i(rect.size) / 2
	var at := middle
	while image.get_pixelv(Vector2i(rect.position) + at).a == 0:
		at.y += 1
	v.scroll = Vector2i(top_left) + at - SceneView.VIEW / 2
	v._place_world()
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = FrameUi.WINDOW.position + top_left + Vector2(at) - Vector2(v.scroll)
	Engine.get_main_loop().root.push_input(event, true)

func test_clicking_door_art_goes_through_the_door():
	var sheet: Dictionary = SceneView._prop_sheet()
	for case in [["gate", Vector2i(13, 0), "world"], ["shop_front", Vector2i(17, 14), "hanseong_shop"]]:
		for part: Dictionary in sheet[case[0]].parts:
			Game.new_game_state_only()
			Game.state.flags = ["hanseong_refugees"] as Array[String]
			var v: SceneView = load("res://view/scene.tscn").instantiate()
			v.no_scene_change = true
			v.rng_seed = 1
			Engine.get_main_loop().root.add_child(v)
			v.load_scene("hanseong_town")
			await until(func(): return not v.busy(), 600, "the scene to be free")
			if part.rect[2] > 8:  # the shop's back corner is a sliver
				_click_art(v, SceneView._rect(part.rect), SceneView._cell(part.anchor),
						case[1] + SceneView._cell(part.cell))
				var frames := 0
				while v.last_goto == "" and frames < 600:
					await Engine.get_main_loop().physics_frame
					frames += 1
				eq(v.last_goto, case[2], "%s %s" % [case[0], part.cell])
			v.queue_free()

func _loaded(id: String, at := Vector2i(-1, -1)) -> SceneView:
	Game.new_game_state_only()
	Game.state.flags = ["hanseong_refugees"] as Array[String]
	Game.state.player_cell = at
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	v.rng_seed = 1
	Engine.get_main_loop().root.add_child(v)
	v.load_scene(id)
	return v

func test_enter_and_leave_stand_right():
	var door: Dictionary = SceneView.read_scene("hanseong_town").doors[0]
	var exit: Dictionary = SceneView.read_scene("hanseong_shop").exits[0]
	var inside := SceneView._cell(door.at)
	var outside := SceneView._cell(exit.at)
	eq(inside, SceneView._cell(exit.cell) - Iso.ahead(exit.facing), "in front of the way out")
	eq(outside, SceneView._cell(door.cell) + Iso.ahead(door.facing), "in front of the door")
	var v := _loaded("hanseong_shop", inside)
	eq(v.player.cell, inside)
	eq(v.player.facing, Iso.facing(SceneView._cell(exit.cell), inside), "looks into the room")
	v.queue_free()
	v = _loaded("hanseong_town", outside)
	eq(v.player.cell, outside)
	eq(v.player.facing, door.facing, "looks out of the door")
	v.queue_free()

func test_exit_arrows_shown():
	var v := _loaded("hanseong_shop")
	eq(v.exit_arrows(), [{"cell": Vector2i(5, 7), "facing": "dl"}] as Array[Dictionary])
	v.queue_free()
	v = _loaded("hanseong_town")
	eq(v.exit_arrows(), [{"cell": Vector2i(13, 1), "facing": "ur"},
			{"cell": Vector2i(14, 1), "facing": "ur"}] as Array[Dictionary])
	v.queue_free()

# The arrow stands above its cell; a click on any of it takes the way out.
func test_click_on_the_arrow_means_its_cell():
	var v := _loaded("hanseong_shop")
	var at := Vector2(Iso.to_px(Vector2i(5, 7))) + Vector2(0, -15)
	eq(v.cell_at(FrameUi.WINDOW.position + at - Vector2(v.scroll)), Vector2i(5, 7))
	v.queue_free()

func test_exit_arrows_blink():
	var v := _loaded("hanseong_shop")
	var seen := {}
	for i in 70:
		await Engine.get_main_loop().physics_frame
		seen[v._arrows[0].modulate] = true
	eq(seen.size(), 2)
	v.queue_free()
