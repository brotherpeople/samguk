extends "res://tests/t.gd"

const PALETTE := {"K": "110", "B": "421", "b": "A63", "s": "DA7", "w": "FEC", "G": "232", "g": "562",
	"l": "994", "N": "124", "n": "358", "c": "8BC", "r": "C31", "R": "611", "y": "EB3", "H": "443", "h": "BA9"}

# Each hex digit times 17, that is, written twice.
func _color(short: String) -> Color:
	return Color(short[0] + short[0] + short[1] + short[1] + short[2] + short[2])

func test_palette_is_the_same_everywhere():
	eq(Fx.MIX.map(func(hex): return Color(hex)), PALETTE.values().map(_color))
	var hud := {"K": Hud.K, "B": Hud.B, "b": Hud.BROWN, "s": Hud.S, "w": Hud.W, "G": Hud.DARK_GREEN,
		"g": Hud.GREEN, "l": Hud.LIGHT_GREEN, "N": Hud.N, "n": Hud.BLUE, "c": Hud.C, "r": Hud.RED,
		"R": Hud.DARK_RED, "y": Hud.Y, "H": Hud.GREY}
	for key in hud:
		eq(hud[key], _color(PALETTE[key]), key)

func test_font_is_hbios():
	eq(Hud.FONT.resource_path, "res://assets/fonts/HBIOS-SYS.ttf")
	eq(Hud.FONT_SIZE, 16)
	eq(Hud.FONT.antialiasing, TextServer.FONT_ANTIALIASING_NONE)
	eq(Hud.FONT.hinting, TextServer.HINTING_NONE)
	eq(Hud.FONT.subpixel_positioning, TextServer.SUBPIXEL_POSITIONING_DISABLED)

func test_names_fit_16px():
	var json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/chiyang.json"))
	for entry: Dictionary in json.units + Game.officers.values():
		var width := Hud.FONT.get_string_size(entry.name, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
		ok(width <= Hud.NAME_WIDTH, "%s %f" % [entry.name, width])
	for cls_name: String in Hud.CLASS_NAMES.values():
		var width := Hud.FONT.get_string_size(cls_name, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
		ok(width <= Hud.NAME_WIDTH, "%s %f" % [cls_name, width])
		ok(544 + width <= Hud.PANEL.end.x - 6, "beside the portrait: " + cls_name)
	ok(Hud.NAME_AT.x >= Hud.PANEL.position.x + 6 and Hud.NAME_AT.x + Hud.NAME_WIDTH <= Hud.PANEL.end.x - 6, "frame")
	ok(Hud.NAME_AT.y >= Hud.PORTRAIT.end.y, "below the portrait")
	ok(Hud.NAME_AT.y + Hud.FONT.get_height(Hud.FONT_SIZE) <= Hud.TROOPS_Y, "above the troop bar")

func test_edge_cells_point_outward():
	var m := MapView.new()
	m.scroll_by(Vector2i(3, 2))
	eq(m.edge_direction(Vector2(m.cell_to_screen(Vector2i(3, 5)))), Vector2i(-1, 0))
	eq(m.edge_direction(Vector2(m.cell_to_screen(Vector2i(16, 2)))), Vector2i(1, -1), "corner")
	eq(m.edge_direction(Vector2(m.cell_to_screen(Vector2i(8, 12)))), Vector2i(0, 1))
	eq(m.edge_direction(Vector2(m.cell_to_screen(Vector2i(8, 6)))), Vector2i.ZERO, "inside")
	eq(m.edge_direction(Vector2(500, 200)), Vector2i.ZERO, "outside the map window")
	m.free()

func test_hovering_an_edge_scrolls_every_8_frames():
	var m := MapView.new()
	var c := Cursor.new()
	c.setup(m)
	var scrolls := [0]
	c.scrolled.connect(func(): scrolls[0] += 1)
	c._mouse = Vector2(m.cell_to_screen(Vector2i(13, 5)))
	for i in 7:
		c._physics_process(0.0)
	eq(m.scroll, Vector2i.ZERO, "frame 7")
	c._physics_process(0.0)
	eq(m.scroll, Vector2i(1, 0)); eq(c.cell, Vector2i(14, 5), "cursor stays under the mouse")
	eq(scrolls[0], 1)
	for i in 8:
		c._physics_process(0.0)
	eq(m.scroll, Vector2i(2, 0))
	for i in 200:
		c._physics_process(0.0)
	eq(m.scroll, Vector2i(10, 0), "stops at the map's end")
	eq(scrolls[0], 10)
	c.active = false
	c._mouse = Vector2(m.cell_to_screen(Vector2i(10, 5)))  # left edge
	for i in 20:
		c._physics_process(0.0)
	eq(m.scroll, Vector2i(10, 0), "locked input")
	c.free()
	m.free()

func test_center_and_minimap_cell():
	var m := MapView.new()
	m.center(Vector2i(12, 8))
	eq(m.scroll, Vector2i(5, 3))
	eq(m.layer.position, Vector2(-160, -96))
	m.center(Vector2i(0, 15))
	eq(m.scroll, Vector2i(0, 5), "clamped")
	m.free()
	var size := Vector2i(24, 16)
	var origin := Hud.minimap_origin(size)
	eq(Hud.minimap_cell(origin, size), Vector2i.ZERO)
	eq(Hud.minimap_cell(origin + Vector2(95, 63), size), Vector2i(23, 15))
	eq(Hud.minimap_cell(origin + Vector2(49, 33), size), Vector2i(12, 8))
	for outside in [Vector2(-1, 0), Vector2(96, 0), Vector2(0, 64)]:
		eq(Hud.minimap_cell(origin + outside, size), Vector2i(-1, -1), str(outside))

func test_ambush_turn_comes_from_rules():
	var rules := RulesData.load_default()
	rules.flag.ambush_turn = 2
	var json := '{"units": [{"id": "a", "name": "a", "nation": "goguryeo", "cls": "cavalry", "side": 1, "cell": [2, 0], "might": 60, "lead": 60, "level": 5, "troops": 400, "hidden": true}]}'
	var s := BattleState.load_battle("gggg\ngggg", json, rules, 1)
	var u: Unit = s.units[0]
	eq(u.appear_turn, 2)
	var seen := Unit.new()  # a visible enemy, or the battle is already won
	seen.side = 1; seen.troops = 100; seen.cls = "foot"
	s.units.append(seen)
	s.turn = 2
	s.end_phase()
	ok(not u.hidden, "revealed on the rules' turn")
	for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/chiyang.json")).units:
		ok(not entry.has("appear_turn"), entry.id)

func test_only_a_counter_turns_the_target():
	var sprites: Array[UnitSprite] = []
	for x in [2, 3]:
		var u := Unit.new()
		u.nation = "baekje"; u.cls = "foot"; u.troops = 100; u.cell = Vector2i(x, 0)
		var sprite := UnitSprite.new()
		sprite.set_unit(u)  # drawn facing right
		sprite.held = true
		sprites.append(sprite)
	Fx.face_off(sprites[0], sprites[1], false)
	ok(sprites[0].region_rect.position.x < 64, "attacker faces right")
	ok(sprites[1].region_rect.position.x < 64, "defender keeps its facing")
	Fx.face_off(sprites[1], sprites[0], true)
	ok(sprites[1].region_rect.position.x >= 64, "countering unit turns")
	ok(sprites[0].region_rect.position.x < 64)
	for sprite in sprites:
		sprite.free()

func test_black_out_is_the_darkest_level():
	var m := MapView.new()
	var c := Cursor.new()
	var hud := Hud.new()
	var fx := Fx.new()
	var notice := Notice.new()
	var s := BattleState.load_battle("gggg\ngggg", '{"units": []}', RulesData.load_default(), 1)
	fx.setup(s, m, c, hud, {}, notice)
	fx.black_out()
	eq(fx.level, Fx.LEVELS.size() - 1)
	ok(fx._shade.visible)
	eq(fx._shade.material.get_shader_parameter("steps"), 3)
	fx.free(); notice.free(); hud.free(); c.free(); m.free()

func test_ui_arrows():
	var arrows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui.json")).get("arrow", {})
	eq(arrows.keys(), ["left", "right", "up", "down"])
	var image := Hud.UI.get_image()
	var mix := Fx.MIX.map(func(hex): return Color(hex))
	for key: String in arrows:
		var r: Array = arrows[key]
		eq(Vector2i(r[2], r[3]), Vector2i(16, 16), key)
		var drawn := 0
		for y in range(r[1], r[1] + r[3]):
			for x in range(r[0], r[0] + r[2]):
				var p := image.get_pixel(x, y)
				if p.a == 0.0:
					continue
				drawn += 1
				ok(p in mix, "%s %d,%d %s" % [key, x, y, p])
		ok(drawn > 0, key)
		var tip: Vector2 = Vector2(r[0], r[1]) + Cursor.ARROW_HOTSPOTS[key]
		ok(image.get_pixelv(Vector2i(tip)).a == 1.0, key + " hotspot on the tip")

func test_mouse_arrow_follows_the_edge():
	var m := MapView.new()
	var c := Cursor.new()
	c.setup(m)
	for edge: Array in [["left", Vector2i(0, 5)], ["right", Vector2i(13, 5)], ["up", Vector2i(5, 0)],
			["down", Vector2i(5, 10)], ["", Vector2i(5, 5)]]:
		c._mouse = Vector2(m.cell_to_screen(edge[1]))
		c._physics_process(0.0)
		eq(c.arrow, edge[0])
	c._mouse = Vector2(m.cell_to_screen(Vector2i(13, 5)))
	c._physics_process(0.0)
	c.active = false
	c._physics_process(0.0)
	eq(c.arrow, "", "locked input")
	c.free()
	m.free()

func test_arrow_scales_with_the_window():
	for window: Array in [[Vector2i(640, 400), 1], [Vector2i(1280, 800), 2], [Vector2i(1920, 1080), 2],
			[Vector2i(2560, 1600), 4], [Vector2i(1280, 500), 1], [Vector2i(320, 200), 1]]:
		eq(Cursor.arrow_scale(window[0]), window[1], str(window[0]))
	var source := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	source.set_pixel(15, 7, Color.WHITE)
	var scaled := Cursor.scaled_arrow(source, Cursor.ARROW_HOTSPOTS.right, 3)
	var image: Image = scaled[0]
	eq(image.get_size(), Vector2i(48, 48))
	eq(scaled[1], Vector2(45, 21))
	eq(image.get_pixel(47, 23), Color.WHITE, "nearest: a 3x3 block")
	eq(image.get_pixel(44, 21).a, 0.0)
	eq(source.get_size(), Vector2i(16, 16), "source kept")

func test_terrain_popup_padding_keeps_it_on_screen():
	eq(Hud.POPUP_PAD, 14)
	var hud := Hud.new()
	hud.setup(RulesData.load_default())
	for c: Vector2i in [Vector2i.ZERO, MapView.VIEW - Vector2i.ONE, Vector2i(MapView.VIEW.x - 1, 0)]:
		hud.show_terrain_popup(MapView.ORIGIN + c * MapView.CELL, "f", "cavalry")
		ok(Rect2(0, 0, 640, 400).encloses(hud._popup_rect), str(hud._popup_rect))
	hud.free()

func test_equipment_effects_carry_a_sign():
	var effects: Array = Game.items.equipment.values().map(func(e): return e.effect)
	for e: String in effects:
		ok(not e.contains("%") or e.contains("+"), e)

# The tail's straight neck reaches through the whole frame, so that it joins the box's navy fill.
func test_dialog_tail_covers_the_frame():
	var r: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/story_ui.json")).tail_down
	eq(DialogBox.TAIL_LAP, 8)
	eq(int(r[3]), 16)
	var sheet: Image = FrameUi.SHEET.get_image()
	for y in DialogBox.TAIL_LAP:
		eq(sheet.get_pixel(int(r[0]) + 2, int(r[1]) + y), Hud.N, "row %d" % y)
