class_name Wander
extends RefCounted

const REACH := 3  # farthest target, in grid steps as the crow flies
const PAUSE_MIN := 30
const PAUSE_MAX := 90

var _zone: Rect2i
var _rng: RandomNumberGenerator

func _init(zone: Rect2i, rng: RandomNumberGenerator) -> void:
	_zone = zone
	_rng = rng

# A reachable zone cell 1..REACH away from `at`, or `at` itself if there is none.
func next_target(at: Vector2i, grid: SceneGrid, occupied: Array[Vector2i], forbidden: Array[Vector2i]) -> Vector2i:
	var targets: Array[Vector2i] = []
	for y in range(_zone.position.y, _zone.end.y):
		for x in range(_zone.position.x, _zone.end.x):
			var c := Vector2i(x, y)
			var d := absi(x - at.x) + absi(y - at.y)
			# path() is empty for `at`, blocked, occupied and cut off cells.
			if d <= REACH and not forbidden.has(c) and not grid.path(at, c, occupied).is_empty():
				targets.append(c)
	return at if targets.is_empty() else targets[_rng.randi_range(0, targets.size() - 1)]

# How long to stand still before the next walk.
func pause_frames() -> int:
	return _rng.randi_range(PAUSE_MIN, PAUSE_MAX)
