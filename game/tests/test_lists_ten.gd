extends "res://tests/t.gd"

# 장수 열 명: 목록이 화면과 대화창을 비키고, 도구 정리가 누구의 것을 다루는지 보이며,
# 조건 창과 상황판 제목이 겹치지 않는다.

func _click_line(v: ItemsView, i: int) -> void:
	v.list.click_line(i)

# After a frame: nodes added to the root before it do not get ready.
func _add(node: Node) -> void:
	await Engine.get_main_loop().physics_frame
	Engine.get_main_loop().root.add_child(node)

func test_shop_receivers_stay_above_the_talk_box():
	var s := ShopView.new()
	await _add(s)
	s.run("hanseong", "merchant")
	s.skip_talk()
	s.pick_item(0)
	s.confirm_count()
	eq(s.list.lines.size(), 10)
	ok(s.list.box().end.y <= DialogBox.BOTTOM_Y, "%s" % s.list.box())
	s.queue_free()

func test_items_view_lists_ten_and_names_whose_and_which():
	Game.state.bag["mongnageunja"].append("yakcho")
	var v := ItemsView.new()
	await _add(v)
	v.open(Game.state)
	eq(v.list.lines.size(), 11)  # ten and 닫기
	ok(Rect2(0, 0, 640, 400).encloses(v.list.box()), "%s" % v.list.box())
	_click_line(v, 5)
	eq(v.list.title, "목라근자의 주머니")
	_click_line(v, 0)
	eq(v.list.title, "목라근자의 약초")
	_click_line(v, 0)  # 건네기
	eq(v.list.title, "약초를 누구에게?")
	eq(v.list.lines.size(), 9)
	ok(Rect2(0, 0, 640, 400).encloses(v.list.box()), "%s" % v.list.box())
	v.queue_free()

func test_conditions_end_mark_clears_the_longest_line():
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/chiyang.json"))
	var long: String = map.victory
	# The longest line at the bottom, beside the mark, is the worst case.
	for lines: Array in [[map.victory, map.defeat], [map.defeat, long]]:
		var typed: Array[String] = []
		typed.assign(lines)
		var box := Hud.conditions_box(typed)
		var words_end := box.position.x + 16 + Hud.FONT.get_string_size(
				typed[1], HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
		var mark_x := box.end.x - Hud.MARK_INSET.x
		if typed[1] == long:
			ok(mark_x - words_end >= 8, "gap %f" % (mark_x - words_end))
		ok(Rect2(MapView.ORIGIN, MapView.VIEW * MapView.CELL).encloses(box), "%s" % box)

# The frame's inner line ends at y 9; HBIOS ink is rows 1..14 of its 16.
func test_list_titles_clear_the_frame_and_the_first_row():
	ok(Hud.LIST_TITLE_Y >= 10, "under the frame %d" % Hud.LIST_TITLE_Y)
	ok(Hud.LIST_TITLE_Y + 15 <= Hud.row_fill(0, 0).position.y, "above the lit first row")
	ok(Hud.row_rect(1, Hud.LIST_ROWS - 1).end.y <= Hud.MINIMAP_BOX.position.y)
