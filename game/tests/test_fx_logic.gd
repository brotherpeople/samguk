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
