extends "res://tests/t.gd"

func test_menu_options_by_class():
	eq(Hud.menu_options("scholar", false), ["격려", "대기", "도구", "취소"])
	eq(Hud.menu_options("foot", true), ["공격", "대기", "도구", "취소"])
	eq(Hud.menu_options("foot", false), ["대기", "도구", "취소"])

func test_terrain_box_values():
	var rules := RulesData.load_default()
	eq(Hud.terrain_text(rules, "f", "cavalry"), "이동 4, 받는 피해 85%, 공격 80%")
	eq(Hud.terrain_text(rules, "v", "scholar"), "이동 1, 받는 피해 90%, 공격 없음")
	eq(Hud.terrain_text(rules, "w", "foot"), "이동 불가", "강")
	eq(Hud.terrain_text(rules, "m", ""), "이동 3, 받는 피해 75%", "부대 없음")

func test_turn_text():
	eq(Hud.turn_text(3, 20), "제 3 / 20 턴")
	eq(Hud.turn_text(3, 0), "제 3 턴")

func test_minimap_scale():
	eq(Hud.minimap_size(Vector2i(24, 16)), Vector2i(96, 64))

func _width(line: String) -> float:
	return Hud.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x

func test_band_fits_longest_chapter():
	for chapter in ["제3장 붉은 깃발을 꺾어라", "제6장 왕의 마지막 싸움"]:
		var cells := FrameUi.band_cells(chapter, "도구상", 103.0)
		eq(cells.chapter.position, FrameUi.BAND.position)
		eq(cells.chapter.size.x, _width(chapter) + 24, chapter)
		eq(cells.building.size.x, _width("도구상") + 24)
		eq(cells.building.position.x, cells.chapter.end.x)
		ok(FrameUi.BAND.encloses(cells.building), str(cells.building))
		eq(cells.title.position.x, cells.building.end.x)
		eq(cells.title.end.x, FrameUi.BAND.end.x)
	var crowded := FrameUi.band_cells("가".repeat(20), "가".repeat(10), 103.0)
	ok(not crowded.has("title"), "no room for the game title")
	ok(FrameUi.BAND.encloses(crowded.building))
	ok(not FrameUi.band_cells("제3장", "", 103.0).has("building"), "no empty box")

func test_list_name():
	var u := Unit.new()
	for pair: Array in [["백제 보병", "보병"], ["고구려 기마 궁수", "기마 궁수"],
			["붉은 깃발 부대", "깃발 부대"], ["근초고왕", "근초고왕"]]:
		u.name = pair[0]
		eq(Hud.list_name(u), pair[1])

func test_row_rect():
	eq(Hud.row_rect(0, 0), Rect2(471, 28, 78, 19))
	eq(Hud.row_rect(1, Hud.LIST_ROWS - 1), Rect2(551, 237, 78, 19))
