extends "res://tests/t.gd"

func test_scroll_follows_edge_by_one():
	var m := MapView.new()
	m.map_size = Vector2i(24, 16)
	m.follow(Vector2i(14, 5))
	eq(m.scroll, Vector2i(1, 0))
	m.follow(Vector2i(23, 15))
	eq(m.scroll, Vector2i(10, 5))
	m.follow(Vector2i(30, 30))
	eq(m.scroll, Vector2i(10, 5), "맵 밖으로 넘기지 않음")
	m.follow(Vector2i(9, 4))
	eq(m.scroll, Vector2i(9, 4), "왼쪽 위로")
	m.free()

func test_cell_to_screen():
	var m := MapView.new()
	eq(m.cell_to_screen(Vector2i(1, 2)), Vector2i(40, 104))
	m.free()

func test_walk_steps_4px():
	var u := Unit.new()
	u.nation = "baekje"; u.cls = "foot"; u.troops = 100; u.cell = Vector2i(2, 3)
	var s := UnitSprite.new()
	s.set_unit(u)
	s.walk([Vector2i(3, 3)] as Array[Vector2i])
	var frames := 0
	while s.walking() and frames < 100:
		s.step_frame()
		frames += 1
		eq(int(s.position.x) % 4, 0)
		eq(int(s.position.y) % 4, 0)
	eq(frames, 8)
	eq(s.position, Vector2(96, 96))
	s.free()

func test_menu_index_at():
	var m := ActionMenu.new()
	m.open(["공격", "대기", "취소"])
	eq(m.index_at(Vector2(0, 0)), 0)
	eq(m.index_at(Vector2(50, 25)), 1)
	eq(m.index_at(Vector2(95, 71)), 2)
	for outside in [Vector2(-1, 0), Vector2(0, -0.5), Vector2(96, 0), Vector2(0, 72), Vector2(-300, 200)]:
		eq(m.index_at(outside), -1, str(outside))
	m.free()

func test_walk_faces_each_horizontal_step():
	var u := Unit.new()
	u.nation = "baekje"; u.cls = "foot"; u.troops = 100; u.cell = Vector2i(2, 2)
	var s := UnitSprite.new()
	s.set_unit(u)  # drawn facing right
	u.cell = Vector2i(2, 4)
	u.facing = -1  # the rules already hold the facing for the end of the move
	s.walk([Vector2i(2, 3), Vector2i(3, 3), Vector2i(3, 4), Vector2i(2, 4)] as Array[Vector2i])
	var left: Array[bool] = []
	while s.walking() and left.size() < 100:
		s.step_frame()
		left.append(s.region_rect.position.x >= 64)
	eq(left.size(), 32)
	eq(left[0], false, "세로 걸음은 방향 유지")
	eq(left[8], false, "오른쪽 걸음")
	eq(left[16], false, "세로 걸음은 방향 유지")
	eq(left[24], true, "왼쪽 걸음")
	eq(left[31], true, "끝나면 unit.facing")
	s.free()

func test_empty_walk_still_finishes():
	var u := Unit.new()
	u.nation = "baekje"; u.cls = "foot"; u.troops = 100
	var s := UnitSprite.new()
	s.set_unit(u)
	var done := [0]
	s.walk([] as Array[Vector2i]).connect(func(): done[0] += 1)
	eq(done[0], 0, "await 전에 보내지 않음")
	s.step_frame()
	s.step_frame()
	eq(done[0], 1)
	s.free()
