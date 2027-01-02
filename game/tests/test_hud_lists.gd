extends "res://tests/t.gd"

# The right panel: both sides' lists, a unit's facts only while it is pointed at, three-colour bars.

const CHIYANG := "res://data/maps/chiyang"

func _view() -> Node:
	await Engine.get_main_loop().physics_frame  # until then nodes added to the root do not get ready
	var v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	var ids: Array[String] = []
	ids.assign(JSON.parse_string(FileAccess.get_file_as_string(CHIYANG + ".json")).sortie.recommended)
	v.begin(ids)
	Engine.get_main_loop().root.add_child(v)
	if not v.hud.has_method("info_unit"):
		failures.append("Hud has no info_unit")
		v.free()
		return null
	if not await until(func(): return not v.hud.conditions.is_empty() or v.dialog.visible, 600, "the start"):
		return null
	v.dev_lock(false)
	v.state = v.State.IDLE
	v.cursor.active = true
	return v

func _named(v: Node, id: String) -> Unit:
	for u: Unit in v.battle.units:
		if u.id == id:
			return u
	return null

func _mouse(v: Node, at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	v.hud._unhandled_input(event)
	v.cursor._unhandled_input(event)

func _over(v: Node, cell: Vector2i) -> void:
	v.map_view.center(cell)
	_mouse(v, Vector2(v.map_view.cell_to_screen(cell)) + Vector2(16, 16))

func _row(v: Node, u: Unit) -> Vector2:
	return (v.hud.call("row_rect", u.side, v.hud.list_rows(u.side).find(u)) as Rect2).get_center()

func test_bar_colour_steps():
	var hud := Hud.new()
	if not hud.has_method("bar_color"):
		failures.append("Hud has no bar_color")
		hud.free()
		return
	for pair: Array in [[500, Hud.GREEN], [301, Hud.GREEN], [300, Hud.Y], [151, Hud.Y], [150, Hud.RED], [0, Hud.RED]]:
		eq(hud.call("bar_color", pair[0], 500), pair[1], str(pair[0]))
	hud.free()

func test_eight_and_twelve_rows_fit_beside_each_other():
	var hud := Hud.new()
	if not hud.has_method("info_unit"):
		failures.append("Hud has no info_unit")
		hud.free()
		return
	var seen: Array[Rect2] = []
	for side_rows: Array in [[0, 8], [1, 12]]:
		for i: int in side_rows[1]:
			var rect: Rect2 = hud.call("row_rect", side_rows[0], i)
			ok(Hud.PANEL.grow(-6).encloses(rect), "inside the frame %s" % rect)
			ok(not rect.intersects(Hud.MINIMAP_BOX), "above the minimap %s" % rect)
			for other in seen:
				ok(not rect.intersects(other), "rows overlap %s %s" % [rect, other])
			seen.append(rect)
	hud.free()

# The two-column rows are narrow: every list name has to fit one.
func test_list_names_fit_a_column():
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CHIYANG + ".json"))
	var officers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/officers.json"))
	for entry: Dictionary in map.units + officers.values():
		var u := Unit.new()
		u.name = entry.name
		var width := Hud.FONT.get_string_size(Hud.list_name(u), HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
		ok(width <= 74, "%s %f" % [entry.name, width])

func test_lists_until_a_unit_is_pointed_at():
	var v = await _view()
	if v == null:
		return
	var king := _named(v, "geunchogo")
	eq(v.hud.info_unit(), null, "the lists at the start, though the cursor is on the king")
	_over(v, king.cell)
	eq(v.hud.info_unit(), king)
	eq(v.hud.box_lines(), ["내가 물러나면 이", "싸움은 끝이다."] as Array[String])
	_over(v, Vector2i(0, 0))
	eq([v.hud.info_unit(), v.hud.box_lines()], [null, [] as Array[String]], "an empty cell")
	var foe := _named(v, "goguryeo_foot")
	_over(v, foe.cell)
	eq(v.hud.info_unit(), foe)
	_mouse(v, Vector2(550, 330))  # the minimap
	eq(v.hud.info_unit(), null, "the mouse has left the map")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_A
	key.pressed = true
	v.hud._unhandled_input(key)
	eq(v.hud.info_unit(), null, "a key that moves nothing points at nothing")
	key = InputEventKey.new()
	key.physical_keycode = KEY_LEFT
	key.pressed = true
	v.hud._unhandled_input(key)
	eq(v.hud.info_unit(), foe, "the keys point with the cursor")
	v.queue_free()

func test_pointing_at_a_row_lights_it_and_keeps_the_lists():
	var v = await _view()
	if v == null:
		return
	if not v.hud.has_method("row_unit"):
		failures.append("Hud has no row_unit")
		v.queue_free()
		return
	var prince := _named(v, "geungusu")
	var foe := _named(v, "goguryeo_tiger")
	_mouse(v, _row(v, prince))
	eq([v.hud.row_unit(), v.hud.info_unit()], [prince, null])
	_mouse(v, _row(v, foe))
	eq([v.hud.row_unit(), v.hud.info_unit()], [foe, null])
	foe.troops = 0
	v.hud.shown_troops[foe] = 0  # as the effects leave it
	_mouse(v, _row(v, foe))
	eq(v.hud.row_unit(), null, "one that is down cannot be clicked")
	ok(not _named(v, "goguryeo_ambush_1") in v.hud.list_rows(1), "an ambush is not listed")
	v.queue_free()

func test_preview_is_inside_the_facts():
	var v = await _view()
	if v == null:
		return
	var king := _named(v, "geunchogo")
	var foe := _named(v, "goguryeo_foot")
	foe.cell = king.cell + Vector2i(1, 0)
	for u: Unit in v.battle.units:
		if u != foe and u.cell == foe.cell:
			u.troops = 0  # out of the way
	v.selected = king
	v.state = v.State.TARGET
	v.cursor.targets = [foe.cell] as Array[Vector2i]
	_over(v, foe.cell)
	v.cursor.jump(foe.cell)
	eq([v.hud.info_unit(), v.hud.box_lines()[0]], [foe, "공격 예상"])
	# A row pointed at meanwhile brings the lists back.
	_mouse(v, _row(v, king))
	eq([v.hud.info_unit(), v.hud.box_lines()], [null, [] as Array[String]])
	v.queue_free()

# 효과가 도는 동안에는 마우스가 지도 밖에 있어도 효과가 가리키는 부대를 보여 준다.
func test_effects_show_their_unit_with_the_mouse_off_the_map():
	var v = await _view()
	if v == null:
		return
	var king := _named(v, "geunchogo")
	_mouse(v, Vector2(550, 330))  # the minimap
	eq(v.hud.info_unit(), null)
	var ended := []
	v.fx.played.connect(func(): ended.append(true))
	v.fx.play([{"type": "buff", "targets": [king], "morale": [king.morale]}])
	if await until(func(): return v.hud._message != "", 600, "the buff"):
		eq(v.hud.info_unit(), king)
	if await until(func(): return not ended.is_empty(), 600, "the end"):
		eq(v.hud.info_unit(), null, "the lists again afterwards")
	v.queue_free()
