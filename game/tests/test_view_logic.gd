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

func test_center_on_clamps():
	var m := MapView.new()
	var at := Vector2i(12, 8)
	eq(at - m.center_on(at), MapView.VIEW / 2, "가운데")
	eq(m.scroll, Vector2i.ZERO, "값만 돌려줌")
	eq(m.center_on(Vector2i.ZERO), Vector2i.ZERO)
	eq(m.center_on(Vector2i(23, 15)), Vector2i(10, 5))
	m.free()

func _unit(side: int, cell: Vector2i) -> Unit:
	var u := Unit.new()
	u.nation = "baekje"; u.cls = "foot"; u.troops = 100; u.morale = 100
	u.side = side; u.cell = cell
	return u

func test_blocked_cells():
	var s := BattleState.load_battle("gggggggggg\ngggggggggg", '{"units": []}', RulesData.load_default(), 1)
	var me := _unit(0, Vector2i(0, 0))
	var ally := _unit(0, Vector2i(1, 0))
	var enemy := _unit(1, Vector2i(0, 1))
	var far := _unit(0, Vector2i(9, 1))
	var hidden := _unit(1, Vector2i(2, 0))
	hidden.hidden = true
	s.units.append_array([me, ally, enemy, far, hidden])
	var view = load("res://view/battle_view.gd").new()
	view.battle = s
	var blocked: Array[Vector2i] = view.blocked_cells(me)
	blocked.sort()
	eq(blocked, [Vector2i(0, 1), Vector2i(1, 0)] as Array[Vector2i])
	var reach := s.move_range(me)
	for c in blocked:
		ok(not reach.has(c), "멈출 수 없음 " + str(c))
	# never set up, so the fade and result nodes have no parent yet
	for node: Node in [view.map_view, view.cursor, view.hud, view.fx._shade, view.fx._result, view.fx, view.notice, view.func_menu, view.dialog, view]:
		node.free()

func test_menu_position_flips():
	var size := Vector2i(112, 88)
	var window := Rect2i(MapView.ORIGIN, MapView.VIEW * MapView.CELL)
	eq(Hud.menu_position(Vector2i(200, 136), size), Vector2i(200 - 4 - size.x, 136), "왼쪽")
	var first_column := Vector2i(window.position.x, 136)
	eq(Hud.menu_position(first_column, size), Vector2i(first_column.x + 36, 136), "첫 열은 오른쪽")
	eq(Hud.menu_position(Vector2i(104, 136), size, false), Vector2i(140, 136), "지형 창은 오른쪽 먼저")
	for left_first in [true, false]:
		for x in MapView.VIEW.x:
			for y in MapView.VIEW.y:
				var unit_at := MapView.ORIGIN + Vector2i(x, y) * MapView.CELL
				var box := Rect2i(Hud.menu_position(unit_at, size, left_first), size)
				ok(window.encloses(box), "창 안 " + str(unit_at))
				ok(not box.intersects(Rect2i(unit_at, Vector2i(32, 32))), "부대를 안 가림 " + str(unit_at))

func test_message_avoids_the_cell():
	var window := Rect2(MapView.ORIGIN, MapView.VIEW * MapView.CELL)
	var size := Hud.message_box(load("res://view/battle_view.gd").NOT_MOVABLE).size
	for at in [MapView.VIEW / 2, Vector2i(7, 0), Vector2i(7, MapView.VIEW.y - 1)]:
		var cell := Rect2(MapView.ORIGIN + at * MapView.CELL, Vector2(32, 32))
		var box := Hud.message_rect(size, cell)
		eq(box.size, size)
		ok(not box.intersects(cell), "칸을 안 가림 " + str(at))
		ok(window.encloses(box), "창 안 " + str(at))
	var middle := Rect2(MapView.ORIGIN + MapView.VIEW / 2 * MapView.CELL, Vector2(32, 32))
	eq(Hud.message_rect(size, middle).position.y, middle.end.y + 8, "아래")
	var low := Rect2(MapView.ORIGIN + Vector2i(7, 10) * MapView.CELL, Vector2(32, 32))
	eq(Hud.message_rect(size, low).end.y, low.position.y - 8, "위")
	eq(Hud.message_rect(size, Rect2()), Hud.message_box(load("res://view/battle_view.gd").NOT_MOVABLE), "피할 칸 없음")

func test_range_darkens_the_rest():
	var m := MapView.new()
	m.show_range({Vector2i(1, 1): 0})
	ok(m._background.texture in MapView.DARK, "어두운 맵")
	m.clear_range()
	ok(m._background.texture in MapView.FRAMES, "원래 맵")
	m.free()

func test_message_box_fits_text():
	var line: String = load("res://view/battle_view.gd").NOT_MOVABLE
	eq(line, "이동 가능한 유닛이 아닙니다")
	var box := Hud.message_box(line)
	ok(box.size.x >= Hud.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x + 16)
	ok(Rect2(MapView.ORIGIN, MapView.VIEW * MapView.CELL).encloses(box))

func test_side_boxes_fit_the_panel():
	ok(Hud.PANEL.grow(-6).encloses(Hud.PREVIEW_BOX))
	ok(Hud.PANEL.grow(-6).encloses(Hud.MINIMAP_BOX))
	ok(not Hud.PREVIEW_BOX.intersects(Hud.MINIMAP_BOX))
	ok(Hud.MINIMAP_BOX.size.y > 76, "지형칸 자리만큼 커짐")
	ok(Hud.MINIMAP_BOX.grow(-4).encloses(Rect2(Hud.minimap_origin(Vector2i(24, 16)), Hud.minimap_size(Vector2i(24, 16)))))

func test_notice_times_out():
	var n := Notice.new()
	var done := [0]
	n.wait(3).connect(func(): done[0] += 1)
	n._physics_process(0.0)
	n._physics_process(0.0)
	eq(done[0], 0)
	n._physics_process(0.0)
	eq(done[0], 1)
	for i in 5:
		n._physics_process(0.0)
	eq(done[0], 1, "한 번만")
	n.wait(0)  # no time limit
	for i in 500:
		n._physics_process(0.0)
	eq(done[0], 1)
	n.free()

# [times closed, times consumed] after feeding one event to an open notice.
func _feed(event: InputEvent) -> Array:
	var n := Notice.new()
	var done := [0, 0]
	n.consume = func(): done[1] += 1
	n.wait(0).connect(func(): done[0] += 1)
	n._input(event)
	n.free()
	return done

func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e

func _click(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	return e

func test_notice_closes_on_accept_cancel_and_click():
	for event: InputEvent in [_key(KEY_Z), _key(KEY_ENTER), _key(KEY_X),
			_click(MOUSE_BUTTON_LEFT), _click(MOUSE_BUTTON_RIGHT)]:
		eq(_feed(event), [1, 1], event.as_text())

func test_notice_swallows_other_input_and_stays():
	for event: InputEvent in [_key(KEY_E), _key(KEY_RIGHT), _click(MOUSE_BUTTON_WHEEL_UP)]:
		eq(_feed(event), [0, 1], event.as_text())
	eq(_feed(InputEventMouseMotion.new()), [0, 0], "motion passes")

func test_bracket_rects():
	# 3px in from the corners of the cell (32, 64, 32×32)
	eq(MapView.bracket_rects(Vector2i(1, 2)), [
		Rect2(35, 67, 8, 2), Rect2(35, 67, 2, 8),  # top left
		Rect2(35, 91, 8, 2), Rect2(35, 85, 2, 8),  # bottom left
		Rect2(53, 67, 8, 2), Rect2(59, 67, 2, 8),  # top right
		Rect2(53, 91, 8, 2), Rect2(59, 85, 2, 8),  # bottom right
	] as Array[Rect2])
