extends "res://tests/t.gd"

func test_menu_options_by_class():
	eq(Hud.menu_options("scholar", false), ["격려", "대기", "취소"])
	eq(Hud.menu_options("foot", true), ["공격", "대기", "취소"])
	eq(Hud.menu_options("foot", false), ["대기", "취소"])

func test_terrain_box_values():
	var rules := RulesData.load_default()
	eq(Hud.terrain_text(rules, "f", "cavalry"), "이동 4, 받는 피해 85%, 공격 80%")
	eq(Hud.terrain_text(rules, "v", "scholar"), "이동 1, 받는 피해 90%, 공격 없음")
	eq(Hud.terrain_text(rules, "w", "foot"), "이동 불가", "강")
	eq(Hud.terrain_text(rules, "m", ""), "이동 3, 받는 피해 75%", "부대 없음")

func test_minimap_scale():
	eq(Hud.minimap_size(Vector2i(24, 16)), Vector2i(96, 64))
