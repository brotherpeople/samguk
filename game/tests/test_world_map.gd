extends "res://tests/t.gd"

const MAPS := ["han", "southeast"]

var w: WorldMap  # the Han map

func load_map(id: String) -> WorldMap:
	return WorldMap.load(FileAccess.get_file_as_string("res://data/world/%s.json" % id))

func before_each():
	w = load_map("han")

func pos(city: String) -> Vector2i:
	return Vector2i(w.cities[city].pos[0], w.cities[city].pos[1])

func test_roads_straight():
	ok(w.road_ok([[0, 0], [8, 0], [16, 8], [20, 16]]))
	ok(not w.road_ok([[0, 0], [10, 3]]))
	for id in MAPS:
		var m := load_map(id)
		for r in m.roads:
			ok(m.road_ok(r.points), "%s %s-%s" % [id, r.a, r.b])

func test_roads_join_their_cities():
	for r in w.roads:
		eq(Vector2i(r.points[0][0], r.points[0][1]), pos(r.a), "%s-%s" % [r.a, r.b])
		eq(Vector2i(r.points[-1][0], r.points[-1][1]), pos(r.b), "%s-%s" % [r.a, r.b])

func test_can_go_only_to_open_connected():
	var open: Array[String] = ["hanseong", "chiyang"]
	ok(w.can_go("hanseong", "chiyang", open))
	ok(w.can_go("chiyang", "hanseong", open))
	ok(not w.can_go("hanseong", "sugok", open), "no direct road")
	ok(not w.can_go("chiyang", "sugok", open), "connected but closed")
	open.append("geumseong")
	ok(not w.can_go("hanseong", "geumseong", open), "open but no road")

func test_walk_points_end_at_city_and_keep_speed():
	var pts := w.walk_points("hanseong", "chiyang", 4)
	eq(pts[-1], Vector2i(w.cities.chiyang.pos[0], w.cities.chiyang.pos[1]))
	for i in range(1, pts.size()):
		var d := (pts[i] - pts[i - 1]).abs()
		ok(maxi(d.x, d.y) <= 4, "step %d" % i)

func test_walk_points_every_road_both_ways_at_every_speed():
	for r in w.roads:
		for trip in [[r.a, r.b], [r.b, r.a]]:
			for step in [2, 4, 8]:
				var prev := pos(trip[0])
				for p in w.walk_points(trip[0], trip[1], step):
					var d := (p - prev).abs()
					var label := "%s>%s step %d at %s" % [trip[0], trip[1], step, p]
					ok(maxi(d.x, d.y) <= step and p != prev, label)
					ok(w.road_ok([[prev.x, prev.y], [p.x, p.y]]), label)
					prev = p
				eq(prev, pos(trip[1]))

func test_walk_points_without_road_is_empty():
	ok(w.walk_points("hanseong", "geumseong", 4).is_empty())

func test_territory_kinds():
	eq(w.kind_at(Vector2(pos("hanseong"))), "own")
	eq(w.kind_at(Vector2(pos("chiyang"))), "own")
	eq(w.kind_at(Vector2(pos("sugok"))), "enemy")
	var s := load_map("southeast")
	eq(s.kind_at(Vector2(s.cities.geumseong.pos[0], s.cities.geumseong.pos[1])), "neutral")
	eq(s.kind_at(Vector2(s.cities.geumgwan.pos[0], s.cities.geumgwan.pos[1])), "friend")

func test_cities_inside_bounds():
	for id in MAPS:
		var m := load_map(id)
		ok(not m.cities.is_empty(), id)
		for city: String in m.cities:
			var p: Array = m.cities[city].pos
			ok(Rect2i(Vector2i.ZERO, m.size).grow(-16).has_point(Vector2i(p[0], p[1])), "%s %s" % [id, city])

func test_territories_closed():
	for id in MAPS:
		var m := load_map(id)
		ok(not m.territories.is_empty(), id)
		for t: Dictionary in m.territories:
			var label := "%s %s" % [id, t.nation]
			var polygon := PackedVector2Array(t.polygon.map(func(p): return Vector2(p[0], p[1])))
			ok(polygon.size() >= 3, label)
			ok(polygon[0] != polygon[-1], label + ": the last point closes back by itself")
			ok(not Geometry2D.triangulate_polygon(polygon).is_empty(), label + ": a simple polygon")
			for p in polygon:
				ok(Rect2(Vector2.ZERO, Vector2(m.size) + Vector2.ONE).has_point(p), label)
			ok(t.kind in ["own", "enemy", "neutral", "friend"], label)
			ok(Rect2i(Vector2i.ZERO, m.size).has_point(Vector2i(t.label_at[0], t.label_at[1])), label)

func test_open_cities_only_on_han():
	var open: Array = ["hanseong", "chiyang"]  # chapter 3
	for file in DirAccess.get_files_at("res://data/scenes"):
		var scene: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenes/" + file))
		for c: Dictionary in scene.get("script", []):
			if c.cmd == "open":
				open.append_array(c.cities)
	for city: String in open:
		ok(w.cities.has(city), city)
		ok(not load_map("southeast").cities.has(city), city)

func test_map_of():
	for id in MAPS:
		for city: String in load_map(id).cities:
			eq(WorldMap.map_of(city), id, city)
	eq(WorldMap.map_of("geumseong"), "southeast")
	eq(WorldMap.map_of("nowhere"), "han")
