extends "res://tests/t.gd"

func test_bar_steps():
	var steps := Fx.bar_steps(500, 300, 500)
	eq(steps.size(), 8)
	var last := 500
	for v in steps:
		ok(v < last, "%d -> %d" % [last, v])
		last = v
	eq(steps[-1], 300)

func test_fade_levels():
	eq(Fx.LEVELS, [1.0, 0.7, 0.4, 0.0])

func test_cursor_stepped_only_for_player_input():
	var m := MapView.new()
	var c := Cursor.new()
	c.setup(m)
	var count := [0]
	c.stepped.connect(func(): count[0] += 1)
	c.jump(Vector2i(3, 3))
	eq(count[0], 0, "scripted jump")
	c._step(Vector2i.RIGHT)
	c._hover(Vector2i(5, 5))
	c._hover(Vector2i(5, 5))
	eq(count[0], 1, "keys only, not the mouse")
	eq(c.cell, Vector2i(5, 5), "the mouse still moves the cursor")
	c.free()
	m.free()

func test_minimap_keeps_drawn_state_until_refreshed():
	var s := BattleState.load_battle("gggg\ngggg", '{"units": []}', RulesData.load_default(), 1)
	var u := Unit.new()
	u.troops = 100
	s.units.append(u)
	var hud := Hud.new()
	hud.draw_minimap(s, Vector2i.ZERO)
	u.cell = Vector2i(2, 1)
	hud.scroll_minimap(Vector2i.ZERO)
	eq(hud._dots, [[Vector2i.ZERO, 0]], "rules ran ahead")
	hud.draw_minimap(s, Vector2i.ZERO)
	eq(hud._dots, [[Vector2i(2, 1), 0]])
	hud.free()
