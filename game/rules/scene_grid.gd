class_name SceneGrid
extends RefCounted

# Also the tie order between paths of equal length.
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var size: Vector2i
var _blocked := {}

func _init(grid_size: Vector2i, blocked: Array[Vector2i]) -> void:
	size = grid_size
	for c in blocked:
		_blocked[c] = true

func walkable(c: Vector2i, occupied: Array[Vector2i] = []) -> bool:
	return Rect2i(Vector2i.ZERO, size).has_point(c) and not _blocked.has(c) and not occupied.has(c)

# Shortest path without the start cell, ending at `to`; empty if there is none.
func path(from: Vector2i, to: Vector2i, occupied: Array[Vector2i] = []) -> Array[Vector2i]:
	var came_from := {from: from}
	var open: Array[Vector2i] = [from]
	var i := 0
	while i < open.size() and not came_from.has(to):
		for d in DIRS:
			var next := open[i] + d
			if not came_from.has(next) and walkable(next, occupied):
				came_from[next] = open[i]
				open.append(next)
		i += 1
	var found: Array[Vector2i] = []
	if came_from.has(to):
		while to != from:
			found.push_front(to)
			to = came_from[to]
	return found
