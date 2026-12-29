extends "res://tests/t.gd"

var w: WorldMap

func before_each():
	w = WorldMap.load(FileAccess.get_file_as_string("res://data/world.json"))

func pos(city: String) -> Vector2i:
	return Vector2i(w.cities[city].pos[0], w.cities[city].pos[1])

func test_roads_use_allowed_angles():
	ok(w.road_ok([[0, 0], [8, 0], [16, 8], [20, 16]]))
	ok(not w.road_ok([[0, 0], [10, 3]]))
	for r in w.roads:
		ok(w.road_ok(r.points), "%s-%s" % [r.a, r.b])

func test_roads_join_their_cities():
	for r in w.roads:
		eq(Vector2i(r.points[0][0], r.points[0][1]), pos(r.a), "%s-%s" % [r.a, r.b])
		eq(Vector2i(r.points[-1][0], r.points[-1][1]), pos(r.b), "%s-%s" % [r.a, r.b])

func test_can_go_only_to_open_connected():
	var open: Array[String] = ["hanseong", "chiyang"]
	ok(w.can_go("hanseong", "chiyang", open))
	ok(w.can_go("chiyang", "hanseong", open))
	ok(not w.can_go("hanseong", "pyeongyang", open))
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
	eq(w.kind_at(Vector2(w.cities.gungnae.pos[0], w.cities.gungnae.pos[1])), "enemy")
	eq(w.kind_at(Vector2(w.cities.hanseong.pos[0], w.cities.hanseong.pos[1])), "own")
	eq(w.kind_at(Vector2(w.cities.geumseong.pos[0], w.cities.geumseong.pos[1])), "neutral")
	ok(not w.cities.has("doksan"))
	eq(w.kind_at(Vector2(pos("sugok"))), "enemy")
	eq(w.kind_at(Vector2(pos("pyeongyang"))), "enemy")
	eq(w.kind_at(Vector2(pos("chiyang"))), "own")
	eq(w.kind_at(Vector2(pos("chimmi"))), "own")
	eq(w.kind_at(Vector2(pos("geumgwan"))), "ally")
