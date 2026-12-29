extends "res://tests/t.gd"

func test_to_px_and_back():
	eq(Iso.to_px(Vector2i(1, 0)), Vector2i(16, 8))
	eq(Iso.to_px(Vector2i(0, 1)), Vector2i(-16, 8))
	for c in [Vector2i(0, 0), Vector2i(3, 5), Vector2i(7, 2)]:
		eq(Iso.to_cell(Iso.to_px(c)), c)
		eq(Iso.to_cell(Iso.to_px(c) + Vector2i(10, 0)), c, "inside the diamond")

func test_lower_on_screen_draws_in_front():
	ok(Iso.depth(Vector2i(2, 3)) > Iso.depth(Vector2i(3, 1)))

func test_facing_and_speed():
	eq(Iso.facing(Vector2i(2, 2), Vector2i(3, 2)), "dr")
	eq(Iso.facing(Vector2i(2, 2), Vector2i(2, 1)), "ur")
	eq([Iso.step_px(0), Iso.step_px(1), Iso.step_px(2)], [Vector2i(2, 1), Vector2i(4, 2), Vector2i(8, 4)])
	eq(16 / Iso.step_px(1).x, 4, "보통 speed crosses one cell in 4 frames")

func test_path_avoids_blocked_and_occupied():
	var g := SceneGrid.new(Vector2i(5, 3), [Vector2i(1, 0), Vector2i(1, 1)] as Array[Vector2i])
	eq(g.path(Vector2i(0, 0), Vector2i(2, 0)), [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(2, 1), Vector2i(2, 0)] as Array[Vector2i])
	eq(g.path(Vector2i(0, 0), Vector2i(1, 0)), [] as Array[Vector2i], "goal blocked")
	eq(g.path(Vector2i(0, 0), Vector2i(2, 0), [Vector2i(1, 2)] as Array[Vector2i]), [] as Array[Vector2i], "an actor closes the only way")
	ok(not g.walkable(Vector2i(-1, 0)), "outside")
