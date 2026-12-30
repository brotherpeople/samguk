class_name Wander
extends RefCounted

const REACH := 2  # longest walk, in grid steps
const PAUSE_MIN := 60
const PAUSE_MAX := 180

var _zone: Rect2i
var _rng: RandomNumberGenerator

func _init(zone: Rect2i, rng: RandomNumberGenerator) -> void:
	_zone = zone
	_rng = rng

# A zone cell to walk to, or `at` itself if there is none. The route there
# (SceneGrid.path) takes at most REACH steps, all in the zone and off `forbidden`.
func next_target(at: Vector2i, grid: SceneGrid, occupied: Array[Vector2i], forbidden: Array[Vector2i]) -> Vector2i:
	var allowed := func(c: Vector2i) -> bool: return _zone.has_point(c) and not forbidden.has(c)
	var targets: Array[Vector2i] = []
	for y in range(_zone.position.y, _zone.end.y):
		for x in range(_zone.position.x, _zone.end.x):
			# Empty for `at`, blocked, occupied and cut off cells; the target is its last cell.
			var route := grid.path(at, Vector2i(x, y), occupied)
			if not route.is_empty() and route.size() <= REACH and route.all(allowed):
				targets.append(route[-1])
	return at if targets.is_empty() else targets[_rng.randi_range(0, targets.size() - 1)]

# How long to stand still before the next walk.
func pause_frames() -> int:
	return _rng.randi_range(PAUSE_MIN, PAUSE_MAX)
