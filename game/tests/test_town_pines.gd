extends "res://tests/t.gd"

# 한성의 소나무(설계서 5.3): 수를 늘리되 길, 출입구, 말을 걸 인물을 가리지 않는다.

func _cell(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

func _town() -> Dictionary:
	return SceneView.read_scene("hanseong_town")

func _cells(kind: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for prop: Dictionary in _town().props:
		if prop.kind == kind:
			out.append(_cell(prop.cell))
	return out

# The cells the player clicks: still figures (before and after), gates and the shop door.
func _targets() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var d := _town()
	for a: Dictionary in d.actors:
		if a.get("still", true):
			out.append(_cell(a.cell))
			if a.has("after"):
				out.append(_cell(a.after.cell))
	for way: Dictionary in d.doors + d.exits:
		out.append(_cell(way.cell))
	return out

# Pixels of a figure's click box that pines drawn in front of the cell paint over (actor_sprite.order).
func _covered(c: Vector2i) -> int:
	var image: Image = (load("res://assets/story/props.png") as Texture2D).get_image()
	var art: Dictionary = SceneView._prop_sheet().pine
	var rect := SceneView._rect(art.rect)
	var box := Rect2i(Iso.to_px(c) - Vector2i(8, 28), Vector2i(16, 30))
	var hidden := {}
	for pine in _cells("pine"):
		if ActorSprite.order(pine) <= ActorSprite.order(c):
			continue
		var at := Iso.to_px(pine) - _cell(art.anchor)
		var over := box.intersection(Rect2i(at, Vector2i(rect.size)))
		for y in range(over.position.y, over.end.y):
			for x in range(over.position.x, over.end.x):
				if image.get_pixelv(Vector2i(rect.position) + Vector2i(x, y) - at).a > 0:
					hidden[Vector2i(x, y)] = true
	return hidden.size()

func test_the_town_has_more_pines_and_no_round_trees():
	eq(_cells("tree").size(), 0)
	ok(_cells("pine").size() > 8, "pines: %d" % _cells("pine").size())

func test_pines_keep_off_roads_ways_and_figures():
	var d := _town()
	var kept: Array[Vector2i] = []
	for c in _targets():
		kept.append_array([c, c + Vector2i.RIGHT, c + Vector2i.DOWN])  # and the two cells in front
	for door: Dictionary in d.doors:
		kept.append(_cell(door.cell) + Iso.ahead(door.facing))
	var taken: Array[Vector2i] = []
	for prop: Dictionary in d.props:
		if prop.kind != "pine":
			for part in SceneView._prop_sheet()[prop.kind].footprint:
				taken.append(_cell(prop.cell) + _cell(part))
	for c in _cells("pine"):
		ok(SceneView._floor_at(d, c) != "dirt", "on the road: %s" % c)
		ok(c not in kept, "on or before a way or a figure: %s" % c)
		ok(c not in taken, "on another prop: %s" % c)
		taken.append(c)

func test_no_pine_is_drawn_over_a_click_target():
	for c in _targets():
		eq(_covered(c), 0, "covered: %s" % c)
	# A walker behind a pine must still show: never half hidden.
	var grid := SceneView.grid_for(_town())
	for a: Dictionary in _town().actors:
		if a.get("still", true):
			continue
		var z: Array = a.zone
		for y in range(z[1], z[1] + z[3]):
			for x in range(z[0], z[0] + z[2]):
				if grid.walkable(Vector2i(x, y)):
					ok(_covered(Vector2i(x, y)) < 240, "%s hidden at %s" % [a.id, Vector2i(x, y)])

func test_no_canopy_hides_the_road():
	var d := _town()
	var grid := SceneView.grid_for(d)
	for y in grid.size.y:
		for x in grid.size.x:
			var c := Vector2i(x, y)
			if SceneView._floor_at(d, c) == "dirt" and grid.walkable(c):
				ok(_covered(c) < 120, "road hidden at %s: %d of 480" % [c, _covered(c)])

func test_gates_and_the_shop_door_stay_clear():
	var ways: Array = _town().doors + _town().exits
	eq(ways.size(), 3)
	for way: Dictionary in ways:
		eq(_covered(_cell(way.cell)), 0, "covered: %s" % way.name)

func test_pines_cut_nobody_off():
	var grid := SceneView.grid_for(_town())
	var start := _cell(_town().player.cell)
	for c in _targets():
		for d in SceneGrid.DIRS:
			if grid.walkable(c + d) and (c + d == start or not grid.path(start, c + d).is_empty()):
				c = start
				break
		eq(c, start, "no way to %s" % c)
