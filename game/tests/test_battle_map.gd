extends "res://tests/t.gd"
var R; var M
func before_each():
	R = RulesData.load_default()
	M = BattleMap.from_text("gggfm\ngwwbg\nggvgg", R)
func mk(cls, cell, side := 0):
	var u = Unit.new(); u.cls = cls; u.cell = cell; u.side = side; u.troops = 100; return u
func test_parse(): eq(M.size, Vector2i(5, 3)); eq(M.terrain_at(Vector2i(3, 0)), "f"); eq(M.terrain_at(Vector2i(3, 1)), "b")
func test_costs():
	eq(M.move_cost("foot", Vector2i(3, 0)), 2); eq(M.move_cost("cavalry", Vector2i(3, 0)), 4)
	eq(M.move_cost("cavalry", Vector2i(4, 0)), 6); eq(M.move_cost("tiger", Vector2i(4, 0)), 1); eq(M.move_cost("foot", Vector2i(1, 1)), -1)
func test_cost_out_of_bounds():
	eq(M.move_cost("foot", Vector2i(-1, 0)), -1); eq(M.move_cost("foot", Vector2i(5, 0)), -1); eq(M.move_cost("foot", Vector2i(0, 3)), -1)
func test_reach_blocked_by_river_and_enemy():
	var u = mk("foot", Vector2i(0, 2)); var foe = mk("foot", Vector2i(0, 1), 1)
	var r = M.reachable(u, [u, foe], 4)
	ok(not r.has(Vector2i(0, 1)), "적 칸에 못 섬"); ok(not r.has(Vector2i(1, 1)), "강")
	ok(r.has(Vector2i(3, 1)), "다리"); eq(r[Vector2i(2, 2)], 2)
	eq(r[Vector2i(0, 2)], 4, "시작 칸")
func test_cannot_pass_through_enemy():
	var u = mk("foot", Vector2i(0, 0)); var foe = mk("foot", Vector2i(1, 0), 1)
	ok(not M.reachable(u, [u, foe], 4).has(Vector2i(2, 0)))
func test_pass_through_ally_but_not_stop():
	var u = mk("foot", Vector2i(0, 0)); var al = mk("foot", Vector2i(1, 0))
	var r = M.reachable(u, [u, al], 4)
	ok(not r.has(Vector2i(1, 0))); ok(r.has(Vector2i(2, 0)))
func test_hidden_and_dead_ignored():
	var u = mk("foot", Vector2i(0, 0))
	var hid = mk("foot", Vector2i(1, 0), 1); hid.hidden = true
	var dead = mk("foot", Vector2i(0, 1), 0); dead.troops = 0
	var r = M.reachable(u, [u, hid, dead], 4)
	ok(r.has(Vector2i(1, 0)), "숨은 부대"); ok(r.has(Vector2i(0, 1)), "쓰러진 부대")
func test_chiyang():
	var text := FileAccess.get_file_as_string("res://data/maps/chiyang.txt")
	var map := BattleMap.from_text(text, R)
	eq(map.size, Vector2i(24, 16))
	for line in text.split("\n", false):
		eq(line.length(), 24, line)
	ok(text.count("b") >= 2, "다리")
	eq(text.count("v"), 2, "마을")
	# A tiger pays the least for rough ground, so only water can stop it.
	ok(_crosses(map), "다리로는 건너감")
	ok(not _crosses(BattleMap.from_text(text.replace("b", "w"), R)), "다리 없이는 못 건너감")
func _crosses(map) -> bool:
	for y in map.size.y:
		var start := Vector2i(0, y)
		if map.move_cost("tiger", start) < 0:
			continue
		for c in map.reachable(mk("tiger", start), [], 10000):
			if c.x == map.size.x - 1:
				return true
	return false
func test_path_matches_reach_cost():
	var u = mk("foot", Vector2i(0, 2)); var al = mk("foot", Vector2i(1, 2)); var foe = mk("foot", Vector2i(0, 1), 1)
	var all := [u, al, foe]
	var reach = M.reachable(u, all, 4)
	for to: Vector2i in reach:
		var path: Array[Vector2i] = M.path_to(u, all, to)
		var at: Vector2i = u.cell
		var spent := 0
		for c in path:
			eq((c - at).length_squared(), 1, "이웃 칸")
			ok(c != foe.cell, "적 칸은 못 지남")
			spent += M.move_cost("foot", c)
			at = c
		eq(at, to)
		eq(spent, 4 - reach[to], "비용 %s" % to)
	eq(M.path_to(u, all, u.cell), [] as Array[Vector2i])
	eq(M.path_to(u, all, al.cell), [] as Array[Vector2i], "아군 칸")
	eq(M.path_to(u, all, Vector2i(1, 1)), [] as Array[Vector2i], "강")
