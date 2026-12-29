extends "res://tests/t.gd"

func test_targets_stay_in_zone_and_avoid_cells():
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var w := Wander.new(Rect2i(2, 2, 4, 4), rng)
	var g := SceneGrid.new(Vector2i(10, 10), [Vector2i(3, 3)] as Array[Vector2i])
	var occupied: Array[Vector2i] = [Vector2i(4, 4)]
	var forbidden: Array[Vector2i] = [Vector2i(2, 5)]
	var seen := {}
	for i in 200:
		var t := w.next_target(Vector2i(3, 4), g, occupied, forbidden)
		seen[t] = true
		ok(Rect2i(2, 2, 4, 4).has_point(t), "in zone %s" % t)
		ok(t != Vector2i(3, 3) and not t in occupied and not t in forbidden, "%s" % t)
		var d: int = abs(t.x - 3) + abs(t.y - 4)
		ok(t == Vector2i(3, 4) or (d >= 1 and d <= 3))
		var p := w.pause_frames(); ok(p >= 30 and p <= 90)
	ok(not seen.has(Vector2i(3, 4)) and seen.size() > 1, "villager moves around %s" % [seen.keys()])

func test_no_room_stays_put():
	var w := Wander.new(Rect2i(0, 0, 1, 1), RandomNumberGenerator.new())
	eq(w.next_target(Vector2i(0, 0), SceneGrid.new(Vector2i(3, 3), [] as Array[Vector2i]), [] as Array[Vector2i], [] as Array[Vector2i]), Vector2i(0, 0))

# A cell that is close as the crow flies but walled off by people is not a target.
func test_unreachable_cell_is_not_chosen():
	var w := Wander.new(Rect2i(0, 0, 3, 1), RandomNumberGenerator.new())
	var g := SceneGrid.new(Vector2i(3, 1), [] as Array[Vector2i])
	eq(w.next_target(Vector2i(0, 0), g, [Vector2i(1, 0)] as Array[Vector2i], [] as Array[Vector2i]), Vector2i(0, 0))

# (2, 0) is 2 cells away, but the way around the person on (1, 0) leaves the zone.
func test_route_does_not_leave_zone():
	var w := Wander.new(Rect2i(0, 0, 3, 1), RandomNumberGenerator.new())
	var g := SceneGrid.new(Vector2i(3, 2), [] as Array[Vector2i])
	eq(w.next_target(Vector2i(0, 0), g, [Vector2i(1, 0)] as Array[Vector2i], [] as Array[Vector2i]), Vector2i(0, 0))

# (2, 0) is 2 cells away, but the way around the wall on (1, 0) takes 4 steps.
func test_route_is_at_most_three_steps():
	var w := Wander.new(Rect2i(0, 0, 3, 2), RandomNumberGenerator.new())
	var g := SceneGrid.new(Vector2i(3, 2), [Vector2i(1, 0)] as Array[Vector2i])
	for i in 50:
		var t := w.next_target(Vector2i(0, 0), g, [] as Array[Vector2i], [] as Array[Vector2i])
		ok(t != Vector2i(2, 0), "%s" % t)

func test_route_does_not_cross_forbidden_cell():
	var w := Wander.new(Rect2i(0, 0, 3, 1), RandomNumberGenerator.new())
	var g := SceneGrid.new(Vector2i(3, 1), [] as Array[Vector2i])
	eq(w.next_target(Vector2i(0, 0), g, [] as Array[Vector2i], [Vector2i(1, 0)] as Array[Vector2i]), Vector2i(0, 0))
